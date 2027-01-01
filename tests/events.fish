set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

fisher install owner/repo
@test 'install fires the install event' "$repo_events" = 'install owner/repo'

fisher install owner/repo
@test 'install fires no event if the plugin is already installed' \
    "$(count $repo_events)" -eq 1

fisher update owner/repo
@test 'update fires no event if the plugin is already up to date' \
    "$(count $repo_events)" -eq 1

command publish owner/repo functions/new.fish
fisher update owner/repo
@test "update fires the update event when the plugin's files change" \
    $repo_events[-1] = 'update owner/repo'

fisher remove owner/repo
@test 'remove fires the uninstall event' $repo_events[-1] = 'uninstall owner/repo'

fisher install owner/repo@v1
@test 'install passes the plugin with its version to the event' \
    $repo_events[-1] = 'install owner/repo@v1'

fisher remove owner/repo
function repo_install --on-event repo_install
    set --global another (functions another)
    set --global output "$(fisher update 2>&1)"
end
fisher install owner/repo owner/another
@test 'install fires events after installing every plugin' -n "$another"
@test 'update fails inside an event handler' \
    "$output" = 'fisher: cannot update while Fisher is running'

function repo_uninstall --on-event repo_uninstall
    set --global files functions/another*
end
fisher remove owner/another owner/repo
@test 'remove fires events before removing any plugin' "$files" = functions/another.fish
