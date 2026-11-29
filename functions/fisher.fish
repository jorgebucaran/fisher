function fisher --argument-names cmd --description "A plugin manager for Fish"
    set --query fisher_path || set --local fisher_path $__fish_config_dir
    set --local fish_plugins $__fish_config_dir/fish_plugins

    if set --erase _fisher_upgraded_to_4_4 && set --query _fisher_plugins
        for var in (set --names | string match -- "_fisher_https_3A_2F_2F_*_files")
            set --universal (string replace -- https_3A_2F_2F_ "" $var) $$var && set --erase $var
        end
        set _fisher_plugins (string replace -- https:// "" $_fisher_plugins)
    end

    if ! set --query argv[1]
        fisher --help >&2
        return 2
    end

    switch "$cmd"
        case -v --version
            echo "fisher, version 5.0.0-next"
        case -h --help
            echo "Usage: fisher install <plugin>...  Install plugins"
            echo "       fisher list                 List installed plugins"
            echo "       fisher list <regex>         List installed plugins matching a regular expression"
            echo "       fisher update <plugin>...   Update installed plugins"
            echo "       fisher update               Make installed plugins match fish_plugins"
            echo "       fisher remove <plugin>...   Remove installed plugins"
            echo "Options:"
            echo "       -v, --version               Display version"
            echo "       -h, --help                  Display help"
            echo "Variables:"
            echo "       fisher_path                 Set the directory where Fisher installs plugins"
            echo "Examples:"
            echo "       fisher install owner/repo@v2           Pin a plugin to a tag, branch or commit"
            echo "       fisher install example.com/owner/repo  Install from a Gitea or Forgejo server"
            echo "       fisher install owner/monorepo//fish    Install from a subdirectory of a repository"
            echo "       fisher install ~/dotfiles/fish         Install from a local directory"
            echo "       fisher list | fisher remove            Remove every plugin, Fisher included"
        case ls list
            string match --entire --regex --ignore-case -- "$argv[2]" $_fisher_plugins
        case install update remove uninstall
            contains -- $cmd uninstall && set cmd remove

            set --local segment_regex '[^/@\s]+'
            set --local path_regex '(?:[/.]|~/).*'
            set --local repo_regex "(?![/~.])$segment_regex(?:/$segment_regex)+"
            set --local subdir_regex "$segment_regex(?:/$segment_regex)*"
            set --local ref_regex '[^@\s]+'
            set --local name_regex "(?:$path_regex|$repo_regex(?://$subdir_regex)?)"

            set --local invalid_of string match --invert --regex -- "^$name_regex(?:@$ref_regex)?\$"
            set --local repo_of string match --regex -- "^$repo_regex"
            set --local to_key string replace --regex -- "^$repo_regex" '\L$0'
            status test-feature regex-easyesc || set to_key[-1] '\\\\L$0'
            set --local name_of string match --regex -- "^$name_regex"
            set --local parts_of string replace --regex -- "^($repo_regex)(?://($subdir_regex))?(?:@($ref_regex))?\$" \$1\n\$2\n\$3
            set --local url_to_plugin string replace --regex --ignore-case -- '^(?:https://)?(?:github\.com/)?(.)' '$1'
            set --local tilde_to_home string replace --regex -- '^~' ~
            set --local home_to_tilde string replace --regex -- "^"(string escape --style=regex -- ~)"/" \~/
            set --local to_var string escape --style=var --

            set --local functions_of string replace --filter --regex -- '.+/functions/([^/]+)\.fish$' '$1'
            set --local snippets_of string replace --filter --regex -- '.+/conf\.d/([^/]+)\.fish$' '$1'
            set --local completions_of string replace --filter --regex -- '.+/completions/([^/]+)\.fish$' '$1'
            set --local commit_of string replace --filter --regex -- '^pax_global_header.*comment=([0-9a-f]{7}).*' '$1'

            if test "$cmd" != update && ! set --query argv[2]
                if ! isatty && read --local --null --delimiter \n --array stdin
                    set --append argv (string trim -- $stdin | string match --invert -- "")
                end

                if ! set --query argv[2]
                    echo "fisher: not enough arguments for command: \"$cmd\"" >&2
                    return 2
                end
            end

            set --local argv_plugins ($url_to_plugin $argv[2..-1])
            set --local file_plugins (test -e $fish_plugins && string trim <$fish_plugins | string match --invert -- "" | $url_to_plugin)
            set --local old_plugins $_fisher_plugins
            set --local remove_plugins
            set --local fetch_plugins
            set --local installed_rows
            set --local updated_rows
            set --local removed_rows
            set --local unchanged_rows
            set --local failed_rows

            if set --local invalid_plugins ($invalid_of $argv_plugins)
                printf "fisher: invalid plugin name: \"%s\"\n" $invalid_plugins >&2
                return 2
            end

            if set --local invalid_plugins ($invalid_of $file_plugins)
                printf "fisher: invalid plugin name in fish_plugins: \"%s\"\n" $invalid_plugins >&2
                return 2
            end

            if test "$cmd" = update && ! set --query argv[2]
                if ! set --query file_plugins[1]
                    printf "fisher: cannot update, no plugins in fish_plugins: \"%s\"\n" ($home_to_tilde $fish_plugins) >&2
                    return 2
                end
            end

            if test "$cmd" = install && ! set --query old_plugins[1]
                set --prepend argv_plugins $file_plugins
            end

            for plugins_var in file_plugins argv_plugins
                set --local plugins

                for plugin in ($tilde_to_home $$plugins_var)
                    if ! $repo_of $plugin >/dev/null
                        string match --quiet -- "/*" $plugin || set plugin $PWD/$plugin
                        set plugin (builtin realpath --no-symlinks $plugin)
                    end

                    if set --local index (contains --index -- ($to_key ($name_of $plugin)) ($to_key ($name_of $plugins)))
                        set plugins[$index] $plugin
                    else
                        set --append plugins $plugin
                    end
                end

                set $plugins_var ($home_to_tilde $plugins)
            end

            set --local old_keys ($to_key ($name_of $old_plugins))
            set --local file_keys ($to_key ($name_of $file_plugins))

            if test "$cmd" = update && ! set --query argv[2]
                set fetch_plugins $file_plugins

                for key in $old_keys
                    contains -- $key $file_keys || set --append remove_plugins $key
                end
            else if test "$cmd" = install
                for plugin in $argv_plugins
                    set --local files_var _fisher_($to_var $plugin)_files
                    set --local commit_var _fisher_($to_var $plugin)_commit
                    set --local missing_files

                    for file in ($tilde_to_home $$files_var)
                        test -e $file || set --append missing_files $file
                    end

                    if contains -- $plugin $old_plugins && ! set --query missing_files[1]
                        set --local at " at "$$commit_var
                        set --append unchanged_rows "unchanged  $plugin$at (already installed)"
                    else
                        set --append fetch_plugins $plugin
                    end
                end
            else
                for plugin in $argv_plugins
                    set --local old_plugin $old_plugins[(contains --index -- ($to_key ($name_of $plugin)) $old_keys)]

                    if ! contains -- ($to_key $plugin) ($to_key ($name_of $old_plugin) $old_plugin)
                        set --append failed_rows "failed     $plugin: not installed"
                    else if test "$cmd" = remove
                        set --append remove_plugins $old_plugin
                    else
                        set --append fetch_plugins $old_plugin
                    end
                end
            end

            if isatty stderr && set --query fetch_plugins[1]
                if test (count $fetch_plugins) = 1
                    echo -n Fetching 1 plugin
                else
                    echo -n Fetching (count $fetch_plugins) plugins
                end
            end >&2

            set --local fish_path (status fish-path)
            test -x "$fish_path" || set fish_path fish

            set --local temp (command mktemp -d)
            set --local pids

            for plugin in $fetch_plugins
                set --local source $temp/($to_var $plugin)

                command mkdir $source.tmp

                fisher_path=$fisher_path $fish_path --no-config --command '
                    set source $argv[1]

                    if set --query argv[3]
                        set repo $argv[2]
                        set subdir $argv[3]
                        set ref $argv[4]
                        test -n "$ref" || set ref HEAD

                        if set path (string replace --regex --ignore-case -- "^gitlab.com/" "" $repo)
                            set name (string split -- / $path)[-1]
                            set url https://gitlab.com/$path/-/archive/$ref/$name-$ref.tar.gz
                        else if string match --quiet -- \*/\*/\* $repo
                            set url https://$repo/archive/$ref.tar.gz
                        else
                            set url https://api.github.com/repos/$repo/tarball/$ref
                        end

                        set http_code (command curl \
                            --disable \
                            --fail \
                            --location \
                            --netrc-optional \
                            --silent \
                            --dump-header $source.headers \
                            --output $source.tgz \
                            --write-out "%{http_code}" $url)
                        set curl_status $status

                        if contains -- $http_code 403 429 && string match --quiet --ignore-case -- "x-ratelimit-remaining: 0*" <$source.headers
                            echo "cannot download $url (rate limit exceeded)"
                        else if test -n "$http_code" && test $http_code -ge 400
                            switch $http_code
                                case 401
                                    echo "cannot download $url (401 Unauthorized)"
                                case 403
                                    echo "cannot download $url (403 Forbidden)"
                                case 404
                                    echo "cannot download $url (404 Not Found)"
                                case 429
                                    echo "cannot download $url (429 Too Many Requests)"
                                case 451
                                    echo "cannot download $url (451 Unavailable For Legal Reasons)"
                                case 500
                                    echo "cannot download $url (500 Internal Server Error)"
                                case 502
                                    echo "cannot download $url (502 Bad Gateway)"
                                case 503
                                    echo "cannot download $url (503 Service Unavailable)"
                                case 504
                                    echo "cannot download $url (504 Gateway Timeout)"
                                case \*
                                    echo "cannot download $url ($http_code)"
                            end
                        else if test $curl_status -ne 0
                            switch $curl_status
                                case 5
                                    echo "cannot download $url (cannot resolve proxy)"
                                case 6
                                    echo "cannot download $url (cannot resolve host)"
                                case 7
                                    echo "cannot download $url (cannot connect)"
                                case 18
                                    echo "cannot download $url (download incomplete)"
                                case 23
                                    echo "cannot download $url (cannot write file)"
                                case 28
                                    echo "cannot download $url (timed out)"
                                case 35
                                    echo "cannot download $url (TLS handshake failed)"
                                case 56
                                    echo "cannot download $url (connection lost)"
                                case 60
                                    echo "cannot download $url (certificate not trusted)"
                                case \*
                                    echo "cannot download $url (curl error $curl_status)"
                            end
                        else if ! command tar \
                                --extract \
                                --gzip \
                                --strip-components=1 \
                                --directory $source.tmp \
                                --file $source.tgz 2>/dev/null
                            echo "cannot extract $url"
                        else if ! test -d $source.tmp/$subdir
                            echo no such directory
                        else
                            command ln -s $source.tmp/$subdir $source
                        end
                    else if command test $argv[2] -ef $fisher_path
                        echo same directory as fisher_path
                    else if test -d $argv[2]
                        command ln -s $argv[2] $source
                    else
                        echo no such directory
                    end
                ' $source ($parts_of ($tilde_to_home $plugin)) >$source.error &

                set --append pids (jobs --last --pid)
            end

            set --query pids[1] && wait $pids 2>/dev/null

            isatty stderr && set --query fetch_plugins[1] && echo -en "\r\033[2K" >&2

            for plugin in $remove_plugins $fetch_plugins
                set --local old_plugin $old_plugins[(contains --index -- ($to_key ($name_of $plugin)) $old_keys)]
                set --local old_files_var _fisher_($to_var "$old_plugin")_files
                set --local old_files ($tilde_to_home $$old_files_var)
                set --local old_all_functions ($functions_of $old_files)
                set --local old_functions (string match --invert -- "_*" $old_all_functions)
                set --local old_commit_var _fisher_($to_var "$old_plugin")_commit
                set --local old_commit $$old_commit_var
                set --local source $temp/($to_var $plugin)
                set --local files $source/{functions,themes,conf.d,completions}/*
                set --local new_files (string replace -- $source $fisher_path $files)
                set --local changed_files
                set --local conflict_rows
                set --local event

                for file in $new_files
                    command diff -r (string replace -- $fisher_path $source $file) $file &>/dev/null || set --append changed_files $file

                    if test -e $file && ! contains -- $file $old_files
                        set --local tilde_file ($home_to_tilde $file)
                        set --local note

                        for other_plugin in $_fisher_plugins
                            set --local other_files_var _fisher_($to_var $other_plugin)_files
                            contains -- $tilde_file $$other_files_var && set note " (owned by $other_plugin)"
                        end

                        if set --query note[1] || contains -- $file $changed_files
                            set --append conflict_rows "           $tilde_file$note"
                        end
                    end
                end

                if contains -- $plugin $remove_plugins
                    set event uninstall

                    for snippet in ($snippets_of $old_files)
                        emit {$snippet}_$event $old_plugin
                    end
                else if ! set --query new_files[1]
                    read --local error <$source.error || set error "not a plugin"
                    set --append failed_rows "failed     $plugin: $error"
                else if set --query conflict_rows[2]
                    set --append failed_rows "failed     $plugin: "(count $conflict_rows)" files would be overwritten" $conflict_rows
                else if set --query conflict_rows[1]
                    set --append failed_rows "failed     $plugin: 1 file would be overwritten" $conflict_rows
                else if test "$plugin" = "$old_plugin" && ! set --query changed_files[1] && test (count $new_files) = (count $old_files)
                    set --local at " at "$old_commit
                    set --query argv[2] && set --append unchanged_rows "unchanged  $plugin$at (already up to date)"
                else
                    set --query old_plugin[1] && set event update || set event install
                end

                if set --query event[1]
                    command rm -rf $old_files
                    functions --erase $old_all_functions

                    for completion in ($completions_of $old_files)
                        complete --erase --command $completion
                    end

                    set --erase $old_files_var $old_commit_var

                    if test $event = uninstall
                        set --local at " at "$old_commit
                        set --local note " ("(string join ", " $old_functions)")"
                        set --append removed_rows "removed    $old_plugin$at$note"
                        set --erase _fisher_plugins[(contains --index -- $old_plugin $_fisher_plugins)]
                    else
                        command mkdir -p $fisher_path/{functions,themes,conf.d,completions}

                        for file in (string replace -- $source/ "" $files)
                            test -e $fisher_path/$file || command cp -RLf $source/$file $fisher_path/$file
                        end

                        set --local new_functions ($functions_of $new_files | string match --invert -- "_*")
                        set --local new_commit (test -e $source.tgz && command gzip -dc $source.tgz 2>/dev/null | command head -c 1024 | $commit_of)

                        set --universal _fisher_($to_var $plugin)_files ($home_to_tilde $new_files)
                        set --query new_commit[1] && set --universal _fisher_($to_var $plugin)_commit $new_commit

                        if test $event = install
                            set --universal --append _fisher_plugins $plugin
                            set --local at " at "$new_commit
                            set --local note " ("(string join ", " $new_functions)")"
                            set --append installed_rows "installed  $plugin$at$note"
                        else
                            set _fisher_plugins[(contains --index -- $old_plugin $_fisher_plugins)] $plugin
                            set --local changes

                            for function in $new_functions
                                contains -- $function $old_functions || set --append changes "added $function"
                            end

                            for function in $old_functions
                                contains -- $function $new_functions || set --append changes "removed $function"
                            end

                            set --local note " ("(string join ", " $changes)")"

                            if test "$old_commit" = "$new_commit"
                                set --local at " at "$new_commit
                                set --append updated_rows "updated    $plugin$at$note"
                            else
                                set --local from " from "$old_commit
                                set --local to " to "$new_commit
                                set --append updated_rows "updated    $plugin$from$to$note"
                            end
                        end

                        for file in (string match --regex -- '.+/[^/]+\.fish$' $new_files)
                            source $file
                            if set --local snippet ($snippets_of $file)
                                emit {$snippet}_$event $plugin
                            end
                        end
                    end
                end
            end

            command rm -rf $temp

            for plugin in $remove_plugins
                set --local index (contains --index -- ($to_key ($name_of $plugin)) ($to_key ($name_of $file_plugins)))
                set --query index[1] && set --erase file_plugins[$index]
            end

            for plugin in $_fisher_plugins
                set --local index (contains --index -- ($to_key ($name_of $plugin)) ($to_key ($name_of $file_plugins)))

                if ! set --query index[1]
                    set --append file_plugins $plugin
                else if test "$cmd" = install && contains -- $plugin $argv_plugins
                    set file_plugins[$index] $plugin
                end
            end

            if test -z "$file_plugins" && ! test -L $fish_plugins
                command rm -f $fish_plugins
            else
                string join \n -- $file_plugins >$fish_plugins
            end

            set --query _fisher_plugins[1] || set --erase _fisher_plugins
            set --local rows $installed_rows $updated_rows $removed_rows $unchanged_rows $failed_rows
            set --query rows[1] && printf "%s\n" $rows || echo "Already up to date with fish_plugins"

            if set --query failed_rows[1]
                return 1
            end
        case \*
            echo "fisher: unknown command or option: \"$cmd\" (see fisher -h for usage)" >&2
            return 2
    end
end
