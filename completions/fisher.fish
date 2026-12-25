complete --command fisher --short v --long version --description 'Display version'
complete --command fisher --short h --long help --description 'Display help'

complete --command fisher --exclusive --condition __fish_use_subcommand --arguments install --description 'Install plugins'
complete --command fisher --exclusive --condition __fish_use_subcommand --arguments list --description 'List installed plugins'
complete --command fisher --exclusive --condition __fish_use_subcommand --arguments update --description 'Update installed plugins'
complete --command fisher --exclusive --condition __fish_use_subcommand --arguments remove --description 'Remove installed plugins'

complete --command fisher --exclusive --condition '__fish_seen_subcommand_from update remove uninstall' --arguments '(fisher list)'
complete --command fisher --condition '__fish_seen_subcommand_from install update remove uninstall' --short n --long dry-run --description 'Show what would change, but do not change anything'
