# Fisher

> A plugin manager for [Fish](https://fishshell.com), the friendly interactive shell.

Fisher installs, updates and removes Fish plugins: functions, completions, key bindings, prompts and themes. It downloads plugins in parallel and installs them where Fish already looks for them. There's nothing to configure and nothing added to your shell startup time. Fisher keeps your plugin list in a single file, so you can get Fish shipshape on a new machine with one command.

## Bootstrap

```console
curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher install jorgebucaran/fisher
```

## Using Fisher

### Installing plugins

Install a plugin from GitHub by its `owner/repo`.

```console
fisher install jorgebucaran/nvm.fish
```

To install from GitLab, Codeberg, SourceHut, or any Gitea or Forgejo server, put the host first: `gitlab.com/owner/repo`, `codeberg.org/owner/repo`, `git.sr.ht/~owner/repo`.

To install a plugin from a subdirectory of a repository, add `//` and the path.

```console
fisher install owner/monorepo//fish
```

You can install a plugin from a local directory too.

```console
fisher install ~/dotfiles/fish
```

To install from a private repository, use a [personal access token](#using-personal-access-tokens).

### Pinning a version

Without a version, you get the latest commit on the default branch. To pin a plugin to a version, add `@` and a tag, branch or [committish](https://git-scm.com/docs/gitglossary#Documentation/gitglossary.txt-aiddefcommit-ishacommit-ishalsocommittish) after its name. In a subdirectory path, the version goes last: `owner/monorepo//fish@version`.

```console
fisher install IlanCosman/tide@v6
```

You can have only one version of a plugin at a time. If you install another, it replaces the one you have.

```console
fisher install IlanCosman/tide@v5
```

To unpin a plugin, install it without a version.

```console
fisher install IlanCosman/tide
```

### Listing plugins

`list` shows your installed plugins.

```console
$ fisher list
jorgebucaran/fisher
jorgebucaran/nvm.fish
owner/monorepo//fish
~/dotfiles/fish
IlanCosman/tide
```

You can filter the list with a regular expression.

```console
$ fisher list tide
IlanCosman/tide
```

### Updating plugins

`update` gets the latest version of a plugin and replaces the one you have unless it's already up to date.

```console
fisher update jorgebucaran/nvm.fish
```

A pinned plugin stays on its version when you update it. If that version is a branch, or a tag that its author moves, you get its newest commit. To change versions, [install the one you want](#pinning-a-version).

Fisher is a plugin too. To update it:

```console
fisher update jorgebucaran/fisher
```

To update every plugin in your [`fish_plugins`](#the-fish_plugins-file) file, run `fisher update` with no arguments.

To see what an update would do, add `--dry-run`. Fisher prints what it would install, update or remove, but does not change anything.

```console
$ fisher update --dry-run
would update   PatrickF1/fzf.fish from 6a61369 to 8d05e94
```

To review the new code before you update, [compare the two commits](https://github.com/PatrickF1/fzf.fish/compare/6a61369...8d05e94).

`--dry-run` works with `install` and `remove` too.

### Removing plugins

```console
fisher remove jorgebucaran/nvm.fish
```

`uninstall` is another name for `remove`. To remove everything, Fisher included, run `fisher list | fisher remove`.

## The `fish_plugins` file

`fish_plugins` lists the plugins you want. You'll find it at `~/.config/fish/fish_plugins`.

Each line is a plugin as you would type it after `fisher install`, with its [version](#pinning-a-version) if it has one. If you pin every plugin to a commit, `fish_plugins` works as a lock file, and Fisher installs the same code on every machine.

Fisher rewrites the file when you install or remove a plugin. You can also edit it yourself and run `fisher update`.

```console
$EDITOR $__fish_config_dir/fish_plugins
```

```diff
jorgebucaran/fisher
- owner/monorepo//fish
~/dotfiles/fish
- IlanCosman/tide
+ IlanCosman/tide@v6
+ PatrickF1/fzf.fish
```

```console
$ fisher update
installed  PatrickF1/fzf.fish at 6a61369 (fzf_configure_bindings)
updated    IlanCosman/tide@v6 from 16cc418 to 748a11d
removed    owner/monorepo//fish at e86efb7 (mono)
```

## Reading the output

```text
installed  PatrickF1/fzf.fish at 6a61369 (fzf_configure_bindings)
└─ 1 ───┘  └─ 2 ────────────┘ └─ 3 ────┘ └─ 4 ──────────────────┘
```

1. The result: `installed`, `updated`, `removed`, `unchanged` or `failed`. Fisher prints the lines in that order, so failures come last.
2. The plugin.
3. The commit. Plugins from a local directory have no commit. When the commit changes, an `updated` line shows the commit the plugin came from and the one it went to. To go back, [pin](#pinning-a-version) the plugin to the commit it came from.
4. The functions you gained or lost. Private functions, whose names start with `_`, are left out.

When a plugin fails, Fisher leaves it as it was and goes on with the others. When a download fails, the `failed` line shows the URL Fisher tried:

```console
$ fisher install PatrickF1/fzf
failed     PatrickF1/fzf: cannot download https://api.github.com/repos/PatrickF1/fzf/tarball/HEAD (HTTP 404)
```

[When files are in the way](#when-a-file-is-in-the-way), Fisher lists them under the `failed` line, one file per line.

The lines go to standard output, failures included. If no plugin fails, Fisher exits with status 0. If any plugin fails, Fisher exits with status 1. If the command line or `fish_plugins` is invalid, Fisher exits with status 2.

## Dotfiles

Fisher can always install your plugins again. There is no need to keep them in your dotfiles. If you copy them to another machine, Fisher has no record of installing them there and [refuses to overwrite](#when-a-file-is-in-the-way) them. Fisher keeps that record in `~/.config/fish/fisher_records`. Keep it out of your dotfiles.

On a new machine, install Fisher and everything in your [`fish_plugins`](#the-fish_plugins-file):

```console
curl -sL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source && fisher update
```

By default, Fisher installs plugins in your Fish configuration, in the same directories as your own functions. To sync your functions but not the plugins, you have two options.

### Keep your functions in a plugin

Put your own functions in a directory laid out [like any plugin](#creating-a-plugin), and install it.

```console
fisher install ~/dotfiles/fish
```

The `functions`, `conf.d`, `completions` and `themes` directories of your Fish configuration now hold only what Fisher installed. You only have to sync `fish_plugins` and `config.fish`.

### Keep plugins in their own directory

Add this to your `config.fish` and start a new shell.

```fish
set --global fisher_path ~/.local/share/fisher

set fish_function_path $fish_function_path[1] $fisher_path/functions $fish_function_path[2..]
set fish_complete_path $fish_complete_path[1] $fisher_path/completions $fish_complete_path[2..]

for file in $fisher_path/conf.d/*.fish
    source $file
end
```

The first line sets `$fisher_path` to the directory where you want Fisher to install plugins. The rest make Fish load functions, completions and `conf.d` files from there. For theme plugins, see [Themes](#themes).

Your plugins are still in your Fish configuration. Run `fisher update` to move them to `$fisher_path`.

The `functions`, `conf.d` and `completions` directories of your Fish configuration now hold only your own files. You can sync them together with `fish_plugins` and `config.fish`.

## Using personal access tokens

Use a [personal access token](https://github.com/settings/tokens) to install from a private repository, or when Fisher says you've reached GitHub's rate limit. For GitHub, add these lines to [`~/.netrc`](https://everything.curl.dev/usingcurl/netrc.html):

```netrc
machine api.github.com
login octocat
password github_pat_11AAAN5JA0H1saaj8H7Q2k...
```

Use your GitHub username as the login and your token as the password.

## When a file is in the way

Fisher never overwrites a file that isn't part of the plugin it is installing or updating. It leaves that plugin as it was and tells you which files are in the way.

```console
$ fisher install jorgebucaran/hydro
failed     jorgebucaran/hydro: 2 files would be overwritten
           ~/.config/fish/functions/fish_mode_prompt.fish (owned by IlanCosman/tide@v6)
           ~/.config/fish/functions/fish_prompt.fish (owned by IlanCosman/tide@v6)
```

This happens when two plugins ship a file with the same name, or when you already have a different file with that name. Remove or rename the file, or remove the other plugin, and run the command again. If the files came with your dotfiles, see [Dotfiles](#dotfiles).

## Creating a plugin

A plugin can have any number of files in `functions`, `conf.d`, `completions` and `themes` directories. Most plugins are a single function or a [configuration snippet](https://fishshell.com/docs/current/index.html#configuration). A plugin with all four looks like this:

```text
ponyo
├── completions
│   └── ponyo.fish
├── conf.d
│   └── ponyo.fish
├── functions
│   └── ponyo.fish
└── themes
    └── ponyo.theme
```

Fisher copies every file and directory inside them, not only `.fish` files.

Every plugin's files end up in the same directories, so file names must be unique. Start private functions with an underscore and your plugin's name: `_ponyo_helper`. Fish hides names with a leading underscore from `functions` and tab completion. Files in `conf.d` run each time a shell starts, so keep them fast. Versions are your git tags and branches, which users pin with `@`.

To try your plugin while you author it, [install it from its directory](#installing-plugins), then update it after each change.

### Event system

Fisher tells a plugin when it is installed, updated or removed through [events](https://fishshell.com/docs/current/cmds/emit.html). The events are named after your `conf.d` file: `ponyo.fish` gets `ponyo_install`, `ponyo_update` and `ponyo_uninstall`.

- `install` fires when the plugin is installed.
- `update` fires when the plugin's files are replaced.
- `uninstall` fires when the plugin is removed, before its files are deleted.

Each handler's first argument is the plugin as you would type it after `fisher install`, including any `@version`. Put your handlers in the `conf.d` directory so they are loaded when the event fires.

```fish
# Defined in ponyo/conf.d/ponyo.fish

function _ponyo_install --on-event ponyo_install --argument-names plugin
    # Set universal variables and other initialization logic.
end

function _ponyo_update --on-event ponyo_update --argument-names plugin
    # Migrate resources, print warnings and other update logic.
end

function _ponyo_uninstall --on-event ponyo_uninstall --argument-names plugin
    # Erase private functions, variables, bindings and other uninstall logic.
end
```

### Themes

Fish [only looks for themes](https://github.com/fish-shell/fish-shell/issues/9456) in `~/.config/fish/themes`. If you set [`$fisher_path`](#keep-plugins-in-their-own-directory), Fisher installs themes in `$fisher_path/themes`, where `fish_config` does not find them.

To fix this, create a symbolic link. If `~/.config/fish/themes` already exists, remove it first.

```console
ln -s $fisher_path/themes $__fish_config_dir/themes
```

## Finding plugins

You can find plugins under the [`fish-plugin`](https://github.com/topics/fish-plugin) topic on GitHub. For a curated list, see [awsm.fish](https://github.com/jorgebucaran/awsm.fish).

To help people find your plugin, [add the `fish-plugin` topic to its repository](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/classifying-your-repository-with-topics#adding-topics-to-your-repository).

## License

[MIT](LICENSE.md)
