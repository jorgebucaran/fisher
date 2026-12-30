set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

command mkdir ~/dotfiles

function hello
    echo hello
end
funcsave --directory ~/dotfiles/fish/functions hello
@test 'install copies your functions from a directory' \
    "$(fisher install ~/dotfiles/fish)" = 'installed  ~/dotfiles/fish (hello)'
@test 'install writes the directory to fish_plugins with ~' \
    "$(string collect <fish_plugins)" = '~/dotfiles/fish'

function bye
    echo bye
end
funcsave --directory ~/dotfiles/fish/functions bye
@test 'update copies a function you add to the directory' \
    "$(fisher update ~/dotfiles/fish)" = 'updated    ~/dotfiles/fish (added bye)'

cd ~/dotfiles
command rm fish/functions/bye.fish
@test 'update reads a path relative to where you are' \
    "$(fisher update ./fish)" = 'updated    ~/dotfiles/fish (removed bye)'
cd $__fish_config_dir

@test 'install fails if a directory has no plugin files' \
    "$(fisher install ~/dotfiles)" = 'failed     ~/dotfiles: not a plugin'
@test 'install fails if a directory does not exist' \
    "$(fisher install ~/dotfiles/functions)" = 'failed     ~/dotfiles/functions: no such directory'

command mkdir -p ~/dotfiles/newline/functions
command touch ~/dotfiles/newline/functions/new\nline.fish
@test 'install fails if a file name has a newline' \
    "$(fisher install ~/dotfiles/newline)" = 'failed     ~/dotfiles/newline: newline in a file name'

command mv fish_plugins ~/dotfiles
command ln -s ~/dotfiles/fish_plugins fish_plugins
fisher install owner/repo
@test 'install follows fish_plugins if it is a link' "$(string collect <~/dotfiles/fish_plugins)" = "\
~/dotfiles/fish
owner/repo"

fisher list | fisher remove
@test 'remove keeps fish_plugins if it is a link' -L fish_plugins

set --local path dotfiles/(string repeat --count 40 nested/)fish
command mkdir -p ~/$path
command cp -R ~/dotfiles/fish/functions ~/$path
@test 'install copies your functions from a directory however long its path is' \
    "$(fisher install ~/$path)" = "installed  ~/$path (hello)"

set --global fisher_path ~/.local/share/fisher
fisher install owner/repo
@test 'install puts plugin files in $fisher_path' -e $fisher_path/functions/repo.fish
@test 'install keeps plugin files out of your Fish configuration' ! -e functions/repo.fish

@test 'install fails if the directory is $fisher_path' \
    "$(fisher install $fisher_path)" = 'failed     ~/.local/share/fisher: same directory as fisher_path'

command chmod a-w ~/.local/share
set fisher_path ~/.local/share/plugins
@test 'install fails if it cannot create $fisher_path' "$(fisher install owner/another)" = "\
failed     owner/another: cannot create directories
           ~/.local/share/plugins (Permission denied)"
command chmod u+w ~/.local/share
