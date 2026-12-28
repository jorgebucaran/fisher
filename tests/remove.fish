set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

fisher install owner/repo
@test 'remove shows the plugin, its commit and its functions' \
    "$(fisher remove owner/repo)" = 'removed    owner/repo at 8434e1c (repo)'
@test 'remove takes the plugin off the list' -z "$(fisher list)"
@test "remove deletes the plugin's files" ! -e functions/repo.fish
@test "remove unloads the plugin's functions right away" -z "$(functions repo)"
@test "remove unloads the plugin's completions right away" -z "$(complete --command repo)"

fisher install owner/repo@v1
fisher remove owner/repo
@test 'remove needs only the name of a pinned plugin' -z "$(fisher list)"

fisher install owner/repo@v1
@test 'remove fails if you give another version' \
    "$(fisher remove owner/repo@v2)" = 'failed     owner/repo@v2: not installed'

fisher remove owner/missing owner/repo
@test 'remove exits with status 1 if a plugin is not installed' $status -eq 1
@test 'remove still removes the other plugins if a plugin is not installed' \
    -z "$(fisher list)"

fisher install owner/MixedCase
fisher remove owner/mixedcase
@test 'remove ignores the case of the repository' -z "$(fisher list)"

fisher install owner/repo
fisher uninstall owner/repo
@test 'uninstall is another name for remove' -z "$(fisher list)"

fisher install owner/repo owner/another
fisher list | fisher remove
@test 'remove reads plugins from standard input' -z "$(fisher list)"

fisher remove </dev/null
@test 'remove exits with status 2 without a plugin' $status -eq 2

fisher remove owner
@test 'remove exits with status 2 if a plugin is invalid' $status -eq 2

fisher install owner/repo
command chmod a-w functions
fisher remove owner/repo
@test "remove exits with status 1 if it cannot delete the plugin's files" $status -eq 1
@test "remove fails if it cannot delete the plugin's files" "$(fisher remove owner/repo)" = "\
failed     owner/repo: cannot remove files
           $__fish_config_dir/functions/repo.fish (Permission denied)"
command chmod u+w functions
@test "remove keeps the plugin if it cannot delete the plugin's files" \
    "$(fisher list)" = owner/repo

fisher remove owner/repo
@test "remove deletes the plugin's files once it can" ! -e functions/repo.fish

set --local self (path normalize (status dirname)/..)
fisher install $self
@test 'remove can remove Fisher itself' \
    "$(fisher remove $self)" = "removed    $self (fisher)"
