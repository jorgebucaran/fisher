set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

fisher install owner/repo >/dev/null
@test "remove shows the plugin, its commit and its functions" \
    (fisher remove owner/repo) = "removed    owner/repo at 8434e1c (repo)"
@test "remove takes the plugin off the list" -z (fisher list)
@test "remove deletes the plugin's files" ! -e functions/repo.fish
@test "remove unloads the plugin's functions right away" -z (functions repo)
@test "remove unloads the plugin's completions right away" -z (complete --command repo)

fisher install owner/repo@v1 >/dev/null
fisher remove owner/repo >/dev/null
@test "remove needs only the name of a pinned plugin" -z (fisher list)

fisher install owner/repo@v1 >/dev/null
@test "remove fails if you give another version" \
    (fisher remove owner/repo@v2) = "failed     owner/repo@v2: not installed"

fisher remove owner/missing owner/repo >/dev/null
@test "remove exits with status 1 if a plugin is not installed" $status -eq 1
@test "remove still removes the other plugins if a plugin is not installed" \
    -z (fisher list)

fisher install owner/MixedCase >/dev/null
fisher remove owner/mixedcase >/dev/null
@test "remove ignores the case of the repository" -z (fisher list)

fisher install owner/repo >/dev/null
fisher uninstall owner/repo >/dev/null
@test "uninstall is another name for remove" -z (fisher list)

fisher install owner/repo owner/another >/dev/null
fisher list | fisher remove >/dev/null
@test "remove reads plugins from standard input" -z (fisher list)

fisher remove </dev/null &>/dev/null
@test "remove exits with status 2 without a plugin" $status -eq 2

fisher remove owner &>/dev/null
@test "remove exits with status 2 if a plugin name is invalid" $status -eq 2
