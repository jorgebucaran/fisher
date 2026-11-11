# Fisher

> A plugin manager for [Fish](https://fishshell.com), the friendly interactive shell.

Fisher installs, updates and removes Fish plugins: functions, completions, key bindings, prompts and themes. It keeps your plugin list in one file, so you can get a new machine shipshape with one command.

- Fits in a single Fish function
- Adds nothing to your shell's startup time
- Downloads plugins concurrently
- Needs no configuration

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

If the plugin is already installed, nothing happens. To get its latest version, see [Updating plugins](#updating-plugins).

To install from GitLab, Codeberg, SourceHut, or any Gitea or Forgejo server, put the host first: `gitlab.com/owner/repo`, `codeberg.org/owner/repo`, `git.sr.ht/~owner/repo`.

To install a plugin from a subdirectory of a repository, add `//` and the path.

```console
fisher install owner/monorepo//fish
```

You can install a plugin from a local directory too.

```console
fisher install ~/path/to/plugin
```

To install from a private repository, add the host and a [personal access token](https://github.com/settings/tokens) to `~/.netrc`. curl reads this file for the host it is downloading from. For GitHub, that looks like this:

```netrc
machine api.github.com
login x
password github_pat_11AAAN5JA0H1saaj8H7Q2k...
```

### Pinning a version

Without a version, you get the latest commit on the default branch. To pin a plugin to a version, add `@` and a tag, branch, or [committish](https://git-scm.com/docs/gitglossary#Documentation/gitglossary.txt-aiddefcommit-ishacommit-ishalsocommittish) after its name. In a subdirectory path, the version goes last: `owner/monorepo//fish@v2`.

```console
fisher install ilancosman/tide@v6
```

You can have only one version of a plugin at a time. If you install another, it replaces the one you have.

```console
fisher install ilancosman/tide@v5
```

To unpin a plugin, install it without a version.

```console
fisher install ilancosman/tide
```

### Listing plugins

`list` shows your installed plugins.

```console
$ fisher list
jorgebucaran/fisher
ilancosman/tide@v6
jorgebucaran/nvm.fish
~/path/to/plugin
```

You can filter the list with a regular expression.

```console
$ fisher list tide
ilancosman/tide@v6
```

### Updating plugins

`update` gets the latest version of a plugin and replaces the one you have unless it's already up to date.

```console
fisher update jorgebucaran/nvm.fish
```

A pinned plugin stays on its version when you update it. If that version is a branch, or a tag that its author moves, you get its newest commit. To change versions, [install the one you want](#pinning-a-version).

Fisher is a plugin too. To upgrade it:

```console
fisher update jorgebucaran/fisher
```

Run `fisher update` with no arguments to update every plugin in your [`fish_plugins`](#the-fish_plugins-file) file.

### Removing plugins

```console
fisher remove jorgebucaran/nvm.fish
```

`uninstall` is another name for `remove`. To remove everything, Fisher included:

```console
fisher list | fisher remove
```

## The `fish_plugins` file

`fish_plugins` lists the plugins you want, one per line, and Fisher makes your machine match it. You'll find it in `$__fish_config_dir/fish_plugins`.

Fisher rewrites the file whenever you install or remove a plugin. You can also edit it yourself and run `fisher update`.

```console
$EDITOR $__fish_config_dir/fish_plugins
```

```diff
jorgebucaran/fisher
- ilancosman/tide@v5
+ ilancosman/tide@v6
jorgebucaran/nvm.fish
+ PatrickF1/fzf.fish
- ~/path/to/plugin
```

```console
fisher update
```

This installs `PatrickF1/fzf.fish`, removes `~/path/to/plugin`, switches `ilancosman/tide` to `@v6`, and updates everything else.

Each line is a plugin as you would type it after `fisher install`, with its [version](#pinning-a-version) if it has one. If you pin every plugin to a commit, `fish_plugins` works as a lock file, and Fisher installs the same code on every machine.

## Dotfiles

If you keep your Fish configuration in your dotfiles, sync `fish_plugins`, not the plugins.

Plugins don't belong in version control, because Fisher can always install them again. If you copy them to another machine, Fisher has no record of installing them there and [refuses to overwrite them](#when-a-file-is-in-the-way).

By default, Fisher installs plugins into `$__fish_config_dir`, in the same directories where your own functions go. To sync your functions but not the plugins, you have two options.

### Keep your functions in a plugin

Put your own functions in a directory laid out [like any plugin](#creating-a-plugin), and install it by path. It has to be at the same path on every machine.

```console
fisher install ~/dotfiles/fish
```

The `functions`, `conf.d`, `completions` and `themes` directories of your Fish configuration now hold only what Fisher installed. Leave them out of your dotfiles, and sync `fish_plugins` and `config.fish`. On a new machine, the [bootstrap](#bootstrap) command installs everything.

### Keep Fisher in its own directory

Add this to your `config.fish` and start a new shell.

```fish
set --global fisher_path ~/.local/share/fisher

set fish_function_path $fish_function_path[1] $fisher_path/functions $fish_function_path[2..-1]
set fish_complete_path $fish_complete_path[1] $fisher_path/completions $fish_complete_path[2..-1]

for file in $fisher_path/conf.d/*.fish
    source $file
end
```

The first line sets `$fisher_path` to the directory where you want Fisher to install plugins. The rest make Fish load functions, completions and `conf.d` files from there. For theme plugins, see [Themes](#themes).

Your Fish configuration now holds only your own files, and you can sync it as it is.

## When a file is in the way

Fisher never overwrites a file that isn't part of the plugin it is installing or updating. It stops and tells you which files are in the way.

```console
$ fisher install owner/prompt
fisher: Cannot install "owner/prompt": please remove or move conflicting files first:
        /home/jorgebucaran/.config/fish/functions/fish_prompt.fish
```

This happens when two plugins ship a file with the same name, or when you have a file of your own with that name. Remove or rename the file, or remove the other plugin, and run the command again. If the files came with your dotfiles, see [Dotfiles](#dotfiles).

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

Every plugin's files end up in the same directories, so file names must be unique. As a rule of thumb, start private functions with an underscore and your plugin's name: `_ponyo_helper`. Fish hides names with a leading underscore from `functions` and tab completion. Files in `conf.d` run each time a shell starts, so keep them fast. Versions are your git tags and branches, which users pin with `@`.

To try your plugin while you author it, [install it from its directory](#installing-plugins), then update it after each change.

### Event system

Fisher tells a plugin when it is installed, updated, or removed through [events](https://fishshell.com/docs/current/cmds/emit.html). The events are named after your `conf.d` file: `ponyo.fish` gets `ponyo_install`, `ponyo_update` and `ponyo_uninstall`.

- `install` fires when the plugin is installed.
- `update` fires when the plugin's files are replaced.
- `uninstall` fires when the plugin is removed, before its files are deleted.

Each handler receives the plugin as written in `fish_plugins`, including any `@version`, as its first argument. Put your handlers in the `conf.d` directory so they are loaded when the event fires.

```fish
# Defined in ponyo/conf.d/ponyo.fish

function _ponyo_install --on-event ponyo_install --argument-names plugin
    # Set universal variables and other initialization logic.
end

function _ponyo_update --on-event ponyo_update --argument-names plugin
    # Migrate resources, print warnings, and other update logic.
end

function _ponyo_uninstall --on-event ponyo_uninstall --argument-names plugin
    functions --erase (functions --all | string match --entire --regex -- "^_ponyo_")
    # Erase variables, bindings, and other uninstall logic.
end
```

### Themes

Fish only looks for themes in `$__fish_config_dir/themes`, and this [cannot be changed yet](https://github.com/fish-shell/fish-shell/issues/9456). If you set [`$fisher_path`](#keep-fisher-in-its-own-directory), Fisher installs themes in `$fisher_path/themes`, where `fish_config` does not find them.

To fix this, create a symbolic link. If `$__fish_config_dir/themes` already exists, remove it first.

```console
ln -s $fisher_path/themes $__fish_config_dir/themes
```

## Finding plugins

Fisher has no central plugin repository. You can find plugins under the [`fish-plugin`](https://github.com/topics/fish-plugin) topic on GitHub. For a curated list, see [awsm.fish](https://github.com/jorgebucaran/awsm.fish).

To help people find your plugin, [add the `fish-plugin` topic to its repository](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/classifying-your-repository-with-topics#adding-topics-to-your-repository).

## Acknowledgments

[Oh My Fish](https://github.com/oh-my-fish/oh-my-fish) was the first popular Fish framework. [@jorgebucaran](https://github.com/jorgebucaran) started Fisher in 2016 as a shell configuration manager for Fish. [@jethrokuan](https://github.com/jethrokuan) supported the project in its early years, and [@PatrickF1](https://github.com/PatrickF1) gave candid feedback many times. Bootstrapping Fisher was [@IlanCosman](https://github.com/IlanCosman)'s idea. Thank you to all our contributors!

## License

[MIT](LICENSE.md)
