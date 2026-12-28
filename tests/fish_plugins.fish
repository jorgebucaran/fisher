set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

fisher install owner/repo owner/another
@test 'install adds a line for each plugin' "$(string collect <fish_plugins)" = "\
owner/repo
owner/another"

fisher install owner/repo@v1
@test "install edits the plugin's line in place" "$(string collect <fish_plugins)" = "\
owner/repo@v1
owner/another"

fisher remove owner/repo
@test "remove deletes the plugin's line" \
    "$(string collect <fish_plugins)" = owner/another

fisher remove owner/another
@test 'remove deletes fish_plugins when no plugins are left' ! -e fish_plugins

printf '%s\n' owner/repo owner/another owner/monorepo//fish >fish_plugins
fisher update
@test 'update installs every plugin in fish_plugins' "$(fisher list)" = "\
owner/repo
owner/another
owner/monorepo//fish"

printf '%s\n' owner/repo@v1 owner/another owner/third >fish_plugins
@test 'update makes your plugins match fish_plugins' "$(fisher update)" = "\
installed  owner/third at 8beb244 (third)
updated    owner/repo@v1 from 8434e1c to 778c1f8
removed    owner/monorepo//fish at 9ee431e (monorepo)"

@test 'update says when your plugins already match fish_plugins' \
    "$(fisher update)" = 'Already up to date with fish_plugins'

printf '%s\n' owner/repo@v2 owner/another owner/third owner/repo@v1 >fish_plugins
fisher update
@test 'update keeps the last line when fish_plugins lists a plugin twice' \
    "$(string collect <fish_plugins)" = "\
owner/repo@v1
owner/another
owner/third"

printf '%s\n' owner/repo@v3 owner/another owner/third owner/monorepo//fish >fish_plugins
@test 'update fails if a line cannot be installed' "$(fisher update)" = "\
installed  owner/monorepo//fish at 9ee431e (monorepo)
failed     owner/repo@v3: cannot download https://api.github.com/repos/owner/repo/tarball/v3 (HTTP 404)"
@test 'update leaves the plugin alone if its line cannot be installed' \
    "$(fisher list '^owner/repo')" = owner/repo@v1
@test 'update keeps a line that cannot be installed' "$(string collect <fish_plugins)" = "\
owner/repo@v3
owner/another
owner/third
owner/monorepo//fish"

printf '' >fish_plugins
@test 'update removes every plugin if fish_plugins is empty' "$(fisher update)" = "\
removed    owner/repo@v1 at 778c1f8 (repo)
removed    owner/another at d3c89ab (another)
removed    owner/third at 8beb244 (third)
removed    owner/monorepo//fish at 9ee431e (monorepo)"

fisher update
@test 'update exits with status 2 without fish_plugins' $status -eq 2

printf '%s\n' owner/repo@v1 owner/another >fish_plugins
fisher install owner/third
@test 'install on a new machine installs every plugin in fish_plugins' "$(fisher list)" = "\
owner/repo@v1
owner/another
owner/third"

printf '%s\n' owner/another owner/third other/repo >fish_plugins
command chmod a-w functions
@test 'update fails if it cannot remove a plugin that is in the way' "$(fisher update)" = "\
failed     owner/repo@v1: cannot remove files
           $__fish_config_dir/functions/repo.fish (Permission denied)
failed     other/repo: cannot copy files
           $__fish_config_dir/functions/repo.fish (owned by owner/repo@v1)"
command chmod u+w functions

printf '%s\n' owner/repo@v1 owner >fish_plugins
fisher update
@test 'update exits with status 2 if a line is not a plugin' $status -eq 2
@test 'update changes nothing if a line is not a plugin' "$(fisher list)" = "\
owner/repo@v1
owner/another
owner/third"

fisher install owner/empty
@test 'install exits with status 2 if a line of fish_plugins is not a plugin' $status -eq 2
