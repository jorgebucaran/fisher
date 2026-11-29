set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

fisher install owner/repo >/dev/null
@test "install fires the install event" "$repo_events" = "install owner/repo"

fisher install owner/repo >/dev/null
@test "install fires no event if the plugin is already installed" \
    (count $repo_events) -eq 1

fisher update owner/repo >/dev/null
@test "update fires no event if the plugin is already up to date" \
    (count $repo_events) -eq 1

command publish owner/repo functions/new.fish
fisher update owner/repo >/dev/null
@test "update fires the update event when the plugin's files change" \
    $repo_events[-1] = "update owner/repo"

fisher remove owner/repo >/dev/null
@test "remove fires the uninstall event" $repo_events[-1] = "uninstall owner/repo"

fisher install owner/repo@v1 >/dev/null
@test "install passes the plugin with its version to the event" \
    $repo_events[-1] = "install owner/repo@v1"
