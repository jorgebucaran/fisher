source (status dirname)/../functions/fisher.fish
set --prepend PATH (status dirname)/stubs
cd $__fish_config_dir

@echo "Installing plugins"

fisher install owner/repo >/dev/null
@test "install adds a plugin you do not have" (fisher list) = owner/repo
@test "install copies the plugin's files" -e functions/repo.fish
@test "install loads the plugin right away" (repo) = owner/repo
@test "install writes the plugin to fish_plugins" (command cat fish_plugins) = owner/repo

command rm functions/repo.fish
fisher install owner/repo >/dev/null
@test "install restores a missing file" -e functions/repo.fish

fisher install owner/missing &>/dev/null
@test "install fails if the repository does not exist" $status = 1

fisher install owner/empty &>/dev/null
@test "install fails if the repository has no plugin files" $status = 1

echo owner/another | fisher install >/dev/null
@test "install reads plugins from standard input" (fisher list another) = owner/another

fisher list | fisher remove >/dev/null

fisher install gitlab.com/owner/repo codeberg.org/owner/repo git.sr.ht/~owner/repo owner/monorepo//fish >/dev/null
@test "install accepts a plugin from GitLab" (fisher list gitlab) = gitlab.com/owner/repo
@test "install accepts a plugin from Codeberg" (fisher list codeberg) = codeberg.org/owner/repo
@test "install accepts a plugin from SourceHut" (fisher list sr.ht) = git.sr.ht/~owner/repo
@test "install accepts a plugin from a subdirectory" (fisher list monorepo) = owner/monorepo//fish

fisher list | fisher remove >/dev/null

@echo "Pinning a version"

fisher install owner/repo@v1 >/dev/null
@test "install pins a plugin to a version" (fisher list) = owner/repo@v1

fisher install owner/repo@v2 >/dev/null
@test "install replaces the version you have with another" (fisher list) = owner/repo@v2
@test "install adds the files that are new in a version" -e completions/repo.fish

fisher install owner/repo@v1 >/dev/null
@test "install deletes the files a version does not have" ! -e completions/repo.fish

fisher install owner/repo >/dev/null
@test "install unpins a plugin if you give no version" (fisher list) = owner/repo

fisher install owner/repo@v3 &>/dev/null
@test "install fails if the version does not exist" $status = 1

fisher install owner/repo owner/repo@v2 >/dev/null
@test "install keeps the last of two versions" (fisher list) = owner/repo@v2

fisher install owner/monorepo//fish@v2 >/dev/null
@test "install pins a subdirectory to a version" (fisher list monorepo) = owner/monorepo//fish@v2

fisher list | fisher remove >/dev/null

@echo "Listing plugins"

fisher install owner/repo owner/another >/dev/null
@test "list shows your installed plugins" (fisher list | string join " ") = "owner/repo owner/another"
@test "list filters plugins with a regular expression" (fisher list '^owner/a') = owner/another

fisher list | fisher remove >/dev/null

@echo "Updating plugins"

fisher install owner/repo >/dev/null
command cp -R (status dirname)/fixtures .
command touch fixtures/api.github.com/repos/owner/repo/tarball/HEAD/functions/new.fish

fixtures=$PWD/fixtures fisher update owner/repo owner/missing &>/dev/null
@test "update fails if a plugin is not installed" $status = 1
@test "update changes nothing if a plugin is not installed" ! -e functions/new.fish

fixtures=$PWD/fixtures fisher update owner/repo >/dev/null
@test "update gets the latest version of a plugin" -e functions/new.fish

command rm -r fixtures

fisher install owner/repo@v1 >/dev/null
fisher update owner/repo >/dev/null
@test "update keeps a pinned plugin on its version" (fisher list) = owner/repo@v1

fisher update owner/repo@v2 &>/dev/null
@test "update fails if you give another version" $status = 1

fisher list | fisher remove >/dev/null

@echo "Removing plugins"

fisher install owner/repo@v1 >/dev/null

fisher remove owner/repo owner/missing &>/dev/null
@test "remove fails if a plugin is not installed" $status = 1
@test "remove changes nothing if a plugin is not installed" (fisher list) = owner/repo@v1

fisher remove owner/repo@v2 &>/dev/null
@test "remove fails if you give another version" $status = 1

fisher remove owner/repo >/dev/null
@test "remove needs only the name" -z (fisher list)
@test "remove deletes the plugin's files" ! -e functions/repo.fish
@test "remove deletes fish_plugins if it would be empty" ! -e fish_plugins

fisher install owner/repo >/dev/null
fisher uninstall owner/repo >/dev/null
@test "uninstall is another name for remove" -z (fisher list)

@echo "The fish_plugins file"

fisher update &>/dev/null
@test "update fails without fish_plugins" $status = 1

echo owner/repo@v1 >fish_plugins
fisher install owner/another >/dev/null
@test "install adds every plugin in fish_plugins on a new machine" (fisher list repo) = owner/repo@v1

echo owner/another >fish_plugins
fisher update >/dev/null
@test "update removes a plugin you delete from fish_plugins" (fisher list) = owner/another

echo owner/repo >>fish_plugins
fisher update >/dev/null
@test "update installs a plugin you add to fish_plugins" (fisher list repo) = owner/repo

printf "%s\n" owner/another owner/repo@v2 >fish_plugins
fisher update >/dev/null
@test "update switches a plugin to the version on its line" (fisher list repo) = owner/repo@v2

printf "%s\n" owner/another owner/repo@v3 >fish_plugins
fisher update &>/dev/null
@test "update fails if a line cannot be installed" $status = 1
@test "update leaves a plugin alone if its line cannot be installed" (fisher list repo) = owner/repo@v2
@test "update keeps a line that cannot be installed" (string match owner/repo@v3 <fish_plugins) = owner/repo@v3

fisher list | fisher remove >/dev/null
command rm fish_plugins

@echo "Keep your functions in a plugin"

command mkdir -p ~/dotfiles/fish/functions
command touch ~/dotfiles/fish/functions/my_function.fish
fisher install ~/dotfiles/fish >/dev/null
@test "install copies your functions from a directory" -e functions/my_function.fish
@test "install writes the directory to fish_plugins with ~" (command cat fish_plugins) = "~/dotfiles/fish"

command touch ~/dotfiles/fish/functions/new.fish
fisher update ~/dotfiles/fish >/dev/null
@test "update copies a function you add to the directory" -e functions/new.fish

fisher list | fisher remove >/dev/null

@echo "Keep Fisher in its own directory"

set --global fisher_path $PWD/fisher

fisher install owner/repo >/dev/null
@test "install puts plugin files in \$fisher_path" -e fisher/functions/repo.fish
@test "install keeps plugin files out of the Fish configuration" ! -e functions/repo.fish

fisher list | fisher remove >/dev/null
command rm -r fisher
set --erase fisher_path

@echo "When a file is in the way"

fisher install owner/repo >/dev/null
fisher install other/repo &>/dev/null
@test "install fails if a file belongs to another plugin" $status = 1
@test "install leaves the other plugin's file alone" (repo) = owner/repo

fisher remove owner/repo >/dev/null
command touch functions/repo.fish
fisher install owner/repo &>/dev/null
@test "install fails if a file of yours is in the way" $status = 1

command cp (status dirname)/fixtures/api.github.com/repos/owner/repo/tarball/HEAD/functions/repo.fish functions
fisher install owner/repo >/dev/null
@test "install accepts a file that is identical to the plugin's" (fisher list) = owner/repo

fisher list | fisher remove >/dev/null

@echo "Event system"

set --erase repo_events

fisher install owner/repo >/dev/null
@test "install fires the install event" "$repo_events" = "install owner/repo"

fisher install owner/repo >/dev/null
fisher update owner/repo >/dev/null
@test "install and update fire no event if nothing changed" (count $repo_events) = 1

command rm functions/repo.fish
fisher update owner/repo >/dev/null
@test "update fires the update event if it replaces the plugin's files" $repo_events[-1] = "update owner/repo"

fisher remove owner/repo >/dev/null
@test "remove fires the uninstall event" $repo_events[-1] = "uninstall owner/repo"
