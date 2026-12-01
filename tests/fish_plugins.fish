set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

fisher install owner/repo owner/another >/dev/null
@test "install adds a line for each plugin" (string collect <fish_plugins) = "\
owner/repo
owner/another"

fisher install owner/repo@v1 >/dev/null
@test "install edits the plugin's line in place" (string collect <fish_plugins) = "\
owner/repo@v1
owner/another"

fisher remove owner/repo >/dev/null
@test "remove deletes the plugin's line" (string collect <fish_plugins) = owner/another

fisher remove owner/another >/dev/null
@test "remove deletes fish_plugins when no plugins are left" ! -e fish_plugins

printf "%s\n" owner/repo owner/another owner/monorepo//fish >fish_plugins
fisher update >/dev/null
@test "update installs every plugin in fish_plugins" (fisher list | string collect) = "\
owner/repo
owner/another
owner/monorepo//fish"

printf "%s\n" owner/repo@v1 owner/another owner/MixedCase >fish_plugins
@test "update makes your plugins match fish_plugins" (fisher update | string collect) = "\
installed  owner/MixedCase at 5801c66 (mixedcase)
updated    owner/repo@v1 from 8434e1c to 778c1f8
removed    owner/monorepo//fish at 9ee431e (monorepo)"

@test "update says when your plugins already match fish_plugins" \
    (fisher update) = "Already up to date with fish_plugins"

printf "%s\n" owner/repo@v2 owner/another owner/MixedCase owner/repo@v1 >fish_plugins
fisher update >/dev/null
@test "update keeps the last line when fish_plugins lists a plugin twice" (string collect <fish_plugins) = "\
owner/repo@v1
owner/another
owner/MixedCase"

printf "%s\n" owner/repo@v3 owner/another owner/MixedCase owner/monorepo//fish >fish_plugins
@test "update fails if a line cannot be installed" (fisher update | string collect) = "\
installed  owner/monorepo//fish at 9ee431e (monorepo)
failed     owner/repo@v3: cannot download https://api.github.com/repos/owner/repo/tarball/v3 (404 Not Found)"
@test "update leaves the plugin alone if its line cannot be installed" \
    (fisher list '^owner/repo') = owner/repo@v1
@test "update keeps a line that cannot be installed" (string collect <fish_plugins) = "\
owner/repo@v3
owner/another
owner/MixedCase
owner/monorepo//fish"

printf "" >fish_plugins
@test "update removes every plugin if fish_plugins is empty" (fisher update | string collect) = "\
removed    owner/repo@v1 at 778c1f8 (repo)
removed    owner/another at d3c89ab (another)
removed    owner/MixedCase at 5801c66 (mixedcase)
removed    owner/monorepo//fish at 9ee431e (monorepo)"

fisher update &>/dev/null
@test "update exits with status 2 without fish_plugins" $status -eq 2

printf "%s\n" owner/repo@v1 owner/another >fish_plugins
fisher install owner/MixedCase >/dev/null
@test "install on a new machine installs every plugin in fish_plugins" (fisher list | string collect) = "\
owner/repo@v1
owner/another
owner/MixedCase"

printf "%s\n" owner/repo@v1 owner >fish_plugins
fisher update &>/dev/null
@test "update exits with status 2 if a line is not a plugin" $status -eq 2
@test "update changes nothing if a line is not a plugin" (fisher list | string collect) = "\
owner/repo@v1
owner/another
owner/MixedCase"

fisher install owner/empty &>/dev/null
@test "install exits with status 2 if a line of fish_plugins is not a plugin" \
    $status -eq 2
