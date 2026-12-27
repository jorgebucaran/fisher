set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

fisher install owner/missing
@test 'install leaves no fisher_records if nothing was installed' ! -e fisher_records

command touch ~/records
command ln -s ~/records fisher_records
fisher install owner/missing
@test 'install keeps fisher_records if it is a link' -L fisher_records
command rm fisher_records

@test 'install shows the plugin, its commit and its functions' \
    "$(fisher install owner/repo)" = 'installed  owner/repo at 8434e1c (repo)'

@test 'install adds a plugin you do not have' "$(fisher list)" = owner/repo
@test "install copies the plugin's files" -e functions/repo.fish

@test 'install does nothing if the plugin is already installed' \
    "$(fisher install owner/repo)" = 'unchanged  owner/repo at 8434e1c (already installed)'

command chmod a-w fisher_records
fisher install owner/another
@test 'install exits with status 1 if it cannot write fisher_records' $status -eq 1
@test "install copies none of the plugin's files if it cannot write fisher_records" \
    ! -e functions/another.fish
@test 'install does not add a line if it cannot write fisher_records' \
    "$(string collect <fish_plugins)" = owner/repo
command chmod u+w fisher_records

command rm functions/repo.fish
fisher install owner/repo
@test 'install restores a missing file' -e functions/repo.fish

fisher install https://github.com/owner/another
@test 'install accepts a GitHub URL' "$(fisher list another)" = owner/another

@test 'list shows your installed plugins' "$(fisher list)" = "\
owner/repo
owner/another"
@test 'list filters plugins with a regular expression' \
    "$(fisher list '^owner/a')" = owner/another

fisher install gitlab.com/owner/repo codeberg.org/owner/repo git.sr.ht/~owner/repo
@test 'install gets a plugin from GitLab' \
    "$(fisher list gitlab)" = gitlab.com/owner/repo
@test 'install gets a plugin from Codeberg' \
    "$(fisher list codeberg)" = codeberg.org/owner/repo
@test 'install gets a plugin from SourceHut' \
    "$(fisher list sr.ht)" = git.sr.ht/~owner/repo

fisher install owner/monorepo//fish
@test 'install gets a plugin from a subdirectory of a repository' \
    "$(fisher list monorepo)" = owner/monorepo//fish
@test 'install copies the file a link points to' -e completions/monorepo.fish

@test 'install fails if the subdirectory does not exist' \
    "$(fisher install owner/monorepo//missing)" = 'failed     owner/monorepo//missing: no such directory'

fisher install owner/repo@v1
@test 'install pins a plugin to a version' \
    "$(fisher list '^owner/repo')" = owner/repo@v1

@test 'install shows the old and the new commit when it replaces a version' \
    "$(fisher install owner/repo@v2)" = 'updated    owner/repo@v2 from 778c1f8 to a154c8e'
@test 'install replaces the version you have with another' \
    "$(fisher list '^owner/repo')" = owner/repo@v2
@test 'install adds the files that are new in a version' -e completions/repo.fish

fisher install owner/repo@v1
@test 'install deletes the files a version does not have' \
    ! -e completions/repo.fish

fisher install owner/repo
@test 'install without a version unpins a plugin' \
    "$(fisher list '^owner/repo')" = owner/repo

fisher install owner/monorepo//fish@v2
@test 'install pins a subdirectory to a version' \
    "$(fisher list monorepo)" = owner/monorepo//fish@v2

@test 'install fails if the version does not exist' \
    "$(fisher install owner/repo@v3)" = 'failed     owner/repo@v3: cannot download https://api.github.com/repos/owner/repo/tarball/v3 (HTTP 404)'

echo owner/repo@v1 | fisher install
@test 'install reads plugins from standard input' \
    "$(fisher list '^owner/repo')" = owner/repo@v1

fisher install </dev/null
@test 'install exits with status 2 without a plugin' $status -eq 2

for name in owner owner/repo@ owner/repo// '~owner/repo' ''
    fisher install $name
    @test "install exits with status 2 if a plugin is invalid: \"$name\"" \
        $status -eq 2
end

fisher install owner/repo@v2 owner
@test 'install changes nothing if a plugin is invalid' \
    "$(fisher list '^owner/repo')" = owner/repo@v1

command mkdir -p owner/repo
fisher install owner/repo
@test 'install gets owner/repo from GitHub, not from ./owner/repo' \
    "$(fisher list '^owner/repo')" = owner/repo

fisher install owner/MixedCase
@test 'install keeps the case you type' "$(fisher list mixed)" = owner/MixedCase

@test 'install fails if the repository does not exist' \
    "$(fisher install owner/missing)" = 'failed     owner/missing: cannot download https://api.github.com/repos/owner/missing/tarball/HEAD (HTTP 404)'

@test 'install fails if the repository has no plugin files' \
    "$(fisher install owner/empty)" = 'failed     owner/empty: not a plugin'

fisher install owner/missing owner/repo@v1
@test 'install exits with status 1 if a repository does not exist' $status -eq 1
@test 'install still installs the other plugins if a repository does not exist' \
    "$(fisher list '^owner/repo')" = owner/repo@v1

@test 'install fails if another plugin has a file with the same name' "$(fisher install other/repo)" = "\
failed     other/repo: 1 file would be overwritten
           $__fish_config_dir/functions/repo.fish (owned by owner/repo@v1)"
@test "install leaves the other plugin's file alone" "$(string collect <functions/repo.fish)" = "\
function repo
    echo owner/repo
end"

fisher remove owner/repo
command touch functions/repo.fish
@test 'install fails if you have a different file with the same name' "$(fisher install owner/repo)" = "\
failed     owner/repo: 1 file would be overwritten
           $__fish_config_dir/functions/repo.fish"

fisher install owner/nested
command mkdir ~/dotfiles
command cp -R $__fish_config_dir/functions ~/dotfiles
fisher remove owner/nested
command cp -R ~/dotfiles/functions $__fish_config_dir
fisher install owner/nested
@test "install adopts files that are identical to the plugin's" \
    "$(fisher list nested)" = owner/nested
@test 'install leaves an identical directory as it is' \
    "$(command ls functions/nested)" = data

command rm functions/repo.fish
command chmod a-w conf.d
fisher install owner/repo
@test "install exits with status 1 if it cannot write the plugin's files" \
    $status -eq 1
@test "install fails if it cannot write the plugin's files" \
    "$(fisher install owner/repo)" = 'failed     owner/repo: cannot copy files'
command chmod u+w conf.d
@test "install does not add the plugin if it cannot write the plugin's files" \
    -z "$(fisher list '^owner/repo')"

for dir in functions conf.d completions
    command chmod a-w $dir
    fisher install owner/repo
    command chmod u+w $dir
    @test "install leaves none of the plugin's files if it cannot write to $dir" \
        -z "$(path filter functions/repo.fish conf.d/repo.fish completions/repo.fish)"
end
