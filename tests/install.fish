set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

@test "install shows the plugin, its commit and its functions" \
    (fisher install owner/repo) = "installed  owner/repo at 8434e1c (repo)"

@test "install adds a plugin you do not have" (fisher list) = owner/repo
@test "install copies the plugin's files" -e functions/repo.fish

@test "install does nothing if the plugin is already installed" \
    (fisher install owner/repo) = "unchanged  owner/repo at 8434e1c (already installed)"

command rm functions/repo.fish
fisher install owner/repo >/dev/null
@test "install restores a missing file" -e functions/repo.fish

fisher install https://github.com/owner/another >/dev/null
@test "install accepts a GitHub URL" (fisher list another) = owner/another

@test "list shows your installed plugins" (fisher list | string collect) = "\
owner/repo
owner/another"
@test "list filters plugins with a regular expression" (fisher list '^owner/a') = owner/another

fisher install gitlab.com/owner/repo codeberg.org/owner/repo git.sr.ht/~owner/repo >/dev/null
@test "install gets a plugin from GitLab" (fisher list gitlab) = gitlab.com/owner/repo
@test "install gets a plugin from Codeberg" (fisher list codeberg) = codeberg.org/owner/repo
@test "install gets a plugin from SourceHut" (fisher list sr.ht) = git.sr.ht/~owner/repo

fisher install owner/monorepo//fish >/dev/null
@test "install gets a plugin from a subdirectory of a repository" \
    (fisher list monorepo) = owner/monorepo//fish
@test "install copies the file a link points to" -e completions/monorepo.fish

@test "install fails if the subdirectory does not exist" \
    (fisher install owner/monorepo//missing) = "failed     owner/monorepo//missing: no such directory"

fisher install owner/repo@v1 >/dev/null
@test "install pins a plugin to a version" (fisher list '^owner/repo') = owner/repo@v1

@test "install shows the old and the new commit when it replaces a version" \
    (fisher install owner/repo@v2) = "updated    owner/repo@v2 from 778c1f8 to a154c8e"
@test "install replaces the version you have with another" (fisher list '^owner/repo') = owner/repo@v2
@test "install adds the files that are new in a version" -e completions/repo.fish

fisher install owner/repo@v1 >/dev/null
@test "install deletes the files a version does not have" ! -e completions/repo.fish

fisher install owner/repo >/dev/null
@test "install without a version unpins a plugin" (fisher list '^owner/repo') = owner/repo

fisher install owner/repo@v1 owner/repo@v2 >/dev/null
@test "install keeps the last of two versions" (fisher list '^owner/repo') = owner/repo@v2

fisher install owner/monorepo//fish@v2 >/dev/null
@test "install pins a subdirectory to a version" (fisher list monorepo) = owner/monorepo//fish@v2

@test "install fails if the version does not exist" \
    (fisher install owner/repo@v3) = "failed     owner/repo@v3: cannot download https://api.github.com/repos/owner/repo/tarball/v3 (404 Not Found)"

echo owner/repo@v1 | fisher install >/dev/null
@test "install reads plugins from standard input" (fisher list '^owner/repo') = owner/repo@v1

fisher install </dev/null &>/dev/null
@test "install exits with status 2 without a plugin" $status -eq 2

for name in owner owner/repo@ owner/repo// \~owner/repo ""
    fisher install $name &>/dev/null
    @test "install exits with status 2 if a plugin name is invalid: \"$name\"" $status -eq 2
end

fisher install owner/repo@v2 owner &>/dev/null
@test "install changes nothing if a plugin name is invalid" (fisher list '^owner/repo') = owner/repo@v1

command mkdir -p owner/repo
fisher install owner/repo >/dev/null
@test "install gets owner/repo from GitHub, not from ./owner/repo" \
    (fisher list '^owner/repo') = owner/repo

fisher install owner/MixedCase >/dev/null
@test "install keeps the case you type" (fisher list mixed) = owner/MixedCase

@test "install fails if the repository does not exist" \
    (fisher install owner/missing) = "failed     owner/missing: cannot download https://api.github.com/repos/owner/missing/tarball/HEAD (404 Not Found)"

@test "install fails if the repository has no plugin files" \
    (fisher install owner/empty) = "failed     owner/empty: not a plugin"

fisher install owner/missing owner/repo@v1 >/dev/null
@test "install exits with status 1 if a repository does not exist" $status -eq 1
@test "install still installs the other plugins if a repository does not exist" (fisher list '^owner/repo') = owner/repo@v1

@test "install fails if another plugin has a file with the same name" (fisher install other/repo | string collect) = "\
failed     other/repo: 1 file would be overwritten
           $__fish_config_dir/functions/repo.fish (owned by owner/repo@v1)"
@test "install leaves the other plugin's file alone" (string collect <functions/repo.fish) = "\
function repo
    echo owner/repo
end"

fisher remove owner/repo >/dev/null
command touch functions/repo.fish
@test "install fails if you have a different file with the same name" (fisher install owner/repo | string collect) = "\
failed     owner/repo: 1 file would be overwritten
           $__fish_config_dir/functions/repo.fish"

fisher install owner/nested >/dev/null
command mkdir ~/dotfiles
command cp -R $__fish_config_dir/functions ~/dotfiles
fisher remove owner/nested >/dev/null
command cp -R ~/dotfiles/functions $__fish_config_dir
fisher install owner/nested >/dev/null
@test "install adopts files that are identical to the plugin's" (fisher list nested) = owner/nested
@test "install leaves an identical directory as it is" (command ls functions/nested) = data
