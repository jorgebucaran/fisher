function fisher --argument-names cmd --description "A plugin manager for Fish"
    set --query fisher_path || set --local fisher_path $__fish_config_dir
    set --local fisher_version 4.4.8
    set --local fish_plugins $__fish_config_dir/fish_plugins

    switch "$cmd"
        case -v --version
            echo "fisher, version $fisher_version"
        case "" -h --help
            echo "Usage: fisher install   <plugins...>  Install plugins"
            echo "       fisher remove    <plugins...>  Remove installed plugins"
            echo "       fisher uninstall <plugins...>  Remove installed plugins (alias)"
            echo "       fisher update    <plugins...>  Update installed plugins"
            echo "       fisher update                  Update all installed plugins"
            echo "       fisher list    [<regex>]       List installed plugins matching regex"
            echo "Options:"
            echo "       -v, --version  Print version"
            echo "       -h, --help     Print this help message"
            echo "Variables:"
            echo "       \$fisher_path  Plugin installation path. Default: $__fish_config_dir" | string replace --regex -- $HOME \~
        case ls list
            string match --entire --regex -- "$argv[2]" $_fisher_plugins
        case install update remove uninstall
            test "$cmd" = uninstall && set cmd remove

            if ! set --query argv[2] && test "$cmd" != update
                isatty || read --local --null --array stdin && set --append argv $stdin
            end

            set --local install_plugins
            set --local update_plugins
            set --local remove_plugins
            set --local fetch_plugins
            set --local old_plugins $_fisher_plugins
            set --local new_plugins $argv[2..-1]
            set --local file_plugins (test -e $fish_plugins && string match --regex -- '^[^\s]+$' <$fish_plugins)
            set --local name_regex '^[~/].*|^[^@]+'
            set --local home_regex (string escape --style=regex -- ~)

            if set --query argv[2]
                test "$cmd" = install && ! set --query old_plugins[1] && set --append new_plugins $file_plugins
            else if test "$cmd" != update
                echo "fisher: Not enough arguments for command: \"$cmd\"" >&2 && return 1
            else if ! set --query file_plugins[1]
                echo "fisher: \"$fish_plugins\" file not found: \"$cmd\"" >&2 && return 1
            else
                set new_plugins $file_plugins
            end

            for array in file_plugins new_plugins
                set --local plugins

                for plugin in (string replace --regex -- '^~' ~ $$array | string replace --regex --ignore-case -- '^https://' '')
                    set plugin (string match --quiet --regex -- '^[/.]' $plugin || test -e "$plugin" && builtin realpath --no-symlinks $plugin || string lower -- $plugin)
                    set --local name (string match --regex -- $name_regex $plugin)
                    set --local index (contains --index -- $name (string match --regex -- $name_regex $plugins)) && set --erase plugins[$index]
                    set --append plugins $plugin
                end

                set $array (string replace --regex -- "^$home_regex/" \~/ $plugins)
            end

            set --local old_names (string match --regex -- $name_regex $old_plugins)
            set --local new_names (string match --regex -- $name_regex $new_plugins)

            if ! set --query argv[2]
                set fetch_plugins $new_plugins

                for name in $old_names
                    contains -- $name $new_names || set --append remove_plugins $name
                end
            else if test "$cmd" = install
                for plugin in $new_plugins
                    set --local files_var _fisher_(string escape --style=var -- $plugin)_files
                    contains -- $plugin $old_plugins || set --append fetch_plugins $plugin

                    for file in (string replace --regex -- '^~' ~ $$files_var)
                        test -e $file || contains -- $plugin $fetch_plugins || set --append fetch_plugins $plugin
                    end
                end
            else
                for plugin in $new_plugins
                    set --local index (contains --index -- $plugin $old_names) && set plugin $old_plugins[$index]

                    if ! contains -- $plugin $old_plugins
                        echo "fisher: Plugin not installed: \"$plugin\"" >&2 && return 1
                    end

                    test "$cmd" = remove && set --append remove_plugins $plugin || set --append fetch_plugins $plugin
                end
            end

            set --local pid_list
            set --local fish_path (status fish-path)
            set --local temp (command mktemp -d)

            echo (set_color --bold)fisher $cmd version $fisher_version(set_color normal)

            for plugin in $fetch_plugins
                set --local source $temp/(string escape --style=var -- $plugin)

                command mkdir $source $source.tmp

                $fish_path --command "
                    if test -e \$argv[1]
                        command cp -Rf \$argv[1]/* \$argv[2]
                    else if string match --quiet -- /\* \$argv[1]
                        echo fisher: Plugin not found: \\\"\$argv[1]\\\" >&2
                        command rm -rf \$argv[2]
                    else
                        set repo (string split -- \@ \$argv[1]) || set repo[2] HEAD
                        set dir (string split --max 1 -- // \$repo[1]) || set dir[2] .

                        if set path (string replace --regex -- '^gitlab.com/' '' \$dir[1])
                            set name (string split -- / \$path)[-1]
                            set url https://gitlab.com/\$path/-/archive/\$repo[2]/\$name-\$repo[2].tar.gz
                        else if string match --quiet -- \*/\*/\* \$dir[1]
                            set url https://\$dir[1]/archive/\$repo[2].tar.gz
                        else
                            set url https://api.github.com/repos/\$dir[1]/tarball/\$repo[2]
                        end

                        echo Fetching (set_color --underline)\$url(set_color normal)

                        set http (command curl -q --silent --netrc-optional -L -o \$argv[2].tgz -w %{http_code} \$url)

                        if test \"\$http\" = 200 && command tar --strip-components=1 -xzC \$argv[2].tmp -f \$argv[2].tgz 2>/dev/null
                            command cp -Rf \$argv[2].tmp/\$dir[2]/. \$argv[2] 2>/dev/null
                        else
                            switch \$http
                                case 404
                                    echo fisher: Plugin not found: \\\"\$argv[1]\\\" >&2
                                case 401 403 429
                                    echo fisher: Access denied or rate limit exceeded: \\\"\$argv[1]\\\" >&2
                                case 000 5\*
                                    echo fisher: Host unavailable: \\\"\$argv[1]\\\" >&2
                                case \*
                                    echo fisher: Download failed: \\\"\$argv[1]\\\" >&2
                            end

                            command rm -rf \$argv[2]
                        end
                    end
                " (string replace --regex -- '^~' ~ $plugin) $source &

                set --append pid_list (jobs --last --pid)
            end

            wait $pid_list 2>/dev/null

            for plugin in $remove_plugins $fetch_plugins
                set --local name (string match --regex -- $name_regex $plugin)
                set --local old_plugin $old_plugins[(contains --index -- $name $old_names)]
                set --local old_files_var _fisher_(string escape --style=var -- "$old_plugin")_files
                set --local old_files (string replace --regex -- '^~' ~ $$old_files_var)
                set --local source $temp/(string escape --style=var -- $plugin)
                set --local files $source/{functions,themes,conf.d,completions}/*

                set --query old_plugin[1] && set --local event update || set --local event install

                if contains -- $plugin $remove_plugins
                    for conf in (string replace --filter --regex -- '.+/conf\.d/([^/]+)\.fish$' '$1' $old_files)
                        emit {$conf}_uninstall $old_plugin
                    end
                    printf "%s\n" Removing\ (set_color red --bold)$old_plugin(set_color normal) "         "$$old_files_var
                    set --erase _fisher_plugins[(contains --index -- $old_plugin $_fisher_plugins)]
                else if ! set --query files[1]
                    test -e $source && echo "fisher: Not a plugin: \"$plugin\"" >&2
                    continue
                else
                    set --local all_files_vars _fisher_(string escape --style=var -- $_fisher_plugins)_files
                    set --local all_files (string replace --regex -- '^~' ~ $$all_files_vars)
                    set --local changed_files
                    set --local conflict_files

                    for file in (string replace -- $source $fisher_path $files)
                        command cmp -s (string replace -- $fisher_path $source $file) $file || set --append changed_files $file
                        test -e $file && ! contains -- $file $old_files && contains -- $file $all_files $changed_files && set --append conflict_files $file
                    end

                    if set --query conflict_files[1]
                        echo -s "fisher: Cannot $event \"$plugin\": please remove or move conflicting files first:" \n"        "$conflict_files >&2
                        continue
                    else if test "$plugin" = "$old_plugin" && ! set --query changed_files[1] && test (count $files) = (count $old_files)
                        set --erase fetch_plugins[(contains --index -- $plugin $fetch_plugins)]
                        continue
                    end
                end

                command rm -rf $old_files
                functions --erase (string replace --filter --regex -- '.+/functions/([^/]+)\.fish$' '$1' $old_files)

                for completion in (string replace --filter --regex -- '.+/completions/([^/]+)\.fish$' '$1' $old_files)
                    complete --erase --command $completion
                end

                set --erase $old_files_var

                contains -- $plugin $remove_plugins && continue

                command mkdir -p $fisher_path/{functions,themes,conf.d,completions}

                for file in (string replace -- $source/ "" $files)
                    command cp -RLf $source/$file $fisher_path/$file
                end

                set --local new_files (string replace -- $source $fisher_path $files | string replace --regex -- "^$home_regex/" \~/)

                set --universal _fisher_(string escape --style=var -- $plugin)_files $new_files
                set --query old_plugin[1] && set _fisher_plugins[(contains --index -- $old_plugin $_fisher_plugins)] $plugin || set --universal --append _fisher_plugins $plugin
                set --append {$event}_plugins $plugin

                set --local action (test $event = install && echo Installing || echo Updating)
                printf "%s\n" $action\ (set_color --bold)$plugin(set_color normal) "           "$new_files

                for file in (string match --regex -- '.+/[^/]+\.fish$' $files | string replace -- $source $fisher_path)
                    source $file
                    if set --local conf (string replace --regex -- '.+conf\.d/([^/]+)\.fish$' '$1' $file)
                        emit {$conf}_$event $plugin
                    end
                end
            end

            command rm -rf $temp

            set --query argv[2] && set --append file_plugins $_fisher_plugins
            set --local commit_plugins

            for plugin in $file_plugins
                contains -- $plugin $old_plugins && ! contains -- $plugin $_fisher_plugins && continue
                contains -- $plugin $commit_plugins || set --append commit_plugins $plugin
            end

            test -z "$commit_plugins" && command rm -f $fish_plugins || printf "%s\n" $commit_plugins >$fish_plugins
            set --query _fisher_plugins[1] || set --erase _fisher_plugins

            set --local total (string match --invert -- '* 0' "Installed "(count $install_plugins) "Updated "(count $update_plugins) "Removed "(count $remove_plugins))

            if set --query total[1]
                echo (string join ", " $total) plugin/s
            else if ! set --query fetch_plugins[1]
                test "$cmd" = install && echo "Nothing to install. Did you mean \"fisher update\"?" || echo "Already up to date"
            end

            test (count $install_plugins $update_plugins) = (count $fetch_plugins)
        case \*
            echo "fisher: Unknown command: \"$cmd\"" >&2 && return 1
    end
end

if set --query _fisher_upgraded_to_4_4
    set --erase _fisher_upgraded_to_4_4
end
