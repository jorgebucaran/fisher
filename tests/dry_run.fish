set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

function snapshot
    for file in (path filter --type file $argv)
        echo $file
        string collect --no-trim-newlines <$file
    end
end

fisher install owner/repo owner/another
command publish owner/repo functions/new.fish
printf '%s\n' owner/repo owner/third >fish_plugins
set --local old_snapshot "$(snapshot **)"

@test 'update --dry-run shows what would change' "$(fisher update --dry-run)" = "\
would install  owner/third at 8beb244 (third)
would update   owner/repo from 8434e1c to 3d8b81d (added new)
would remove   owner/another at d3c89ab (another)"

@test 'install --dry-run shows what would be installed' \
    "$(fisher install --dry-run owner/third)" = 'would install  owner/third at 8beb244 (third)'

@test 'remove --dry-run shows what would be removed' \
    "$(fisher remove --dry-run owner/repo)" = 'would remove   owner/repo at 8434e1c (repo)'

@test '--dry-run does not change anything' "$(snapshot **)" = "$old_snapshot"
