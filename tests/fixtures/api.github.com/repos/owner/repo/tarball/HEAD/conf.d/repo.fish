function _repo_install --on-event repo_install --argument-names plugin
    set --global --append repo_events "install $plugin"
end

function _repo_update --on-event repo_update --argument-names plugin
    set --global --append repo_events "update $plugin"
end

function _repo_uninstall --on-event repo_uninstall --argument-names plugin
    set --global --append repo_events "uninstall $plugin"
end
