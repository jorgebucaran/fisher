set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

fisher install owner/repo
command publish owner/repo functions/new.fish
@test 'update gets the latest commit and shows what changed' \
    "$(fisher update owner/repo)" = 'updated    owner/repo from 8434e1c to 3d8b81d (added new)'
@test 'update copies the files the latest commit adds' -e functions/new.fish

@test 'update does nothing if the plugin is already up to date' \
    "$(fisher update owner/repo)" = 'unchanged  owner/repo at 3d8b81d (already up to date)'

command publish --remove owner/repo functions/new.fish
@test 'update shows the functions the latest commit removes' \
    "$(fisher update owner/repo)" = 'updated    owner/repo from 3d8b81d to 8434e1c (removed new)'
@test 'update deletes the files the latest commit removes' ! -e functions/new.fish

command publish owner/repo functions/new.fish
fisher install owner/repo@v1
fisher update owner/repo
@test 'update keeps a pinned plugin on its version' ! -e functions/new.fish

command publish owner/repo@v1 functions/later.fish
@test 'update gets the latest commit of the version a plugin is pinned to' \
    "$(fisher update owner/repo)" = 'updated    owner/repo@v1 from 778c1f8 to 8ce054a (added later)'

@test 'update fails if you give another version' \
    "$(fisher update owner/repo@v2)" = 'failed     owner/repo@v2: not installed'

fisher install owner/another
command publish owner/another functions/new.fish
fisher update owner/missing owner/another
@test 'update exits with status 1 if a plugin is not installed' $status -eq 1
@test 'update still updates the other plugins if a plugin is not installed' -e functions/new.fish

@test "update says when you have reached GitHub's rate limit" \
    "$(curl_stub_ratelimit_remaining=0 fisher update owner/another)" = 'failed     owner/another: cannot download https://api.github.com/repos/owner/another/tarball/HEAD (rate limit exceeded)'

command publish owner/another functions/another.fish 'function another; echo updated; end'
fisher update owner/another
@test 'update loads the new version right away' "$(another)" = updated

command publish owner/repo@v1 functions/another.fish
@test 'update fails if another plugin has a file with the same name' \
    "$(fisher update owner/repo)" = "\
failed     owner/repo@v1: 1 file would be overwritten
           $__fish_config_dir/functions/another.fish (owned by owner/another)"

fisher update owner
@test 'update exits with status 2 if a plugin is invalid' $status -eq 2

command cp (status fish-path) $TMPDIR/old-fish
$TMPDIR/old-fish --command "
    source $(functions --details fisher)
    command rm -f $TMPDIR/old-fish
    fisher update owner/another"
@test 'update works after fish is upgraded in the same shell' $status -eq 0

command publish owner/another functions/locked.fish
command chmod a-w functions
fisher update owner/another
@test "update exits with status 1 if it cannot replace the plugin's files" $status -eq 1
@test "update fails if it cannot replace the plugin's files" \
    "$(fisher update owner/another)" = "\
failed     owner/another: cannot remove files
           $__fish_config_dir/functions/another.fish (Permission denied)
           $__fish_config_dir/functions/new.fish (Permission denied)"
command chmod u+w functions
