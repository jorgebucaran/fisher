function fisher --argument-names cmd --description 'A plugin manager for Fish'
    switch $version
        case '3.1.*' '3.2.*'
            echo "fisher: unsupported Fish version: '$version' (Fisher needs Fish 3.3 or newer)" >&2
            return 2
    end

    set --query fisher_path || set --local fisher_path $__fish_config_dir
    set --local fish_plugins_file $__fish_config_dir/fish_plugins
    set --local fisher_records_file $__fish_config_dir/fisher_records

    set --local segment_regex '[^/@\s]+'
    set --local ref_regex '\S+'
    set --local subdirectory_regex "$segment_regex(?:/$segment_regex)*"
    set --local repository_regex "(?![.~])$segment_regex(?:/$segment_regex)+"
    set --local name_regex "($repository_regex)(//($subdirectory_regex))?"
    set --local path_regex '(?:/|\.|~/)(?:.*\S)?'
    set --local plugin_regex "(?:($path_regex)|$name_regex(?:@($ref_regex))?)"

    set --local invalid_of string match --invert --regex -- "^$plugin_regex\z"
    set --local is_path string match --quiet --regex -- "^$path_regex\z"
    set --local is_absolute string match --quiet --regex -- '^/'
    set --local key_of string replace --regex -- "^$plugin_regex\z" '$1\L$2\E$3'
    status test-feature regex-easyesc || set key_of[-1] '$1\\\\L$2\\\\E$3'
    set --local ref_of string replace --regex -- "^$plugin_regex\z" '$5'
    set --local parts_of string replace --regex -- "^$plugin_regex\z" '$1\n$2\n$4\n$5'
    set --local url_to_plugin string replace --regex --ignore-case -- '^(?:https://)?(?:github\.com/)?(.)' '$1'
    set --local tilde_to_home string replace --regex -- '^~' ~
    set --local home_to_tilde string replace --regex -- '^'(string escape --style=regex -- ~)'/' '~/'

    set --local functions_of string replace --filter --regex -- '.+/functions/([^/]+)\.fish$' '$1'
    set --local public_of string match --invert -- '_*'
    set --local snippets_of string replace --filter --regex -- '.+/conf\.d/([^/]+)\.fish$' '$1'
    set --local completions_of string replace --filter --regex -- '.+/completions/([^/]+)\.fish$' '$1'

    set --local encode string escape --style=url --
    set --local decode string unescape --style=url --
    set --local plugin_of string match --regex -- '(?<=plugin=)\S+'
    set --local commit_of string match --regex -- '(?<=commit=)\S+'
    set --local files_of string match --all --regex -- '(?<=file=)\S+'

    if set --local fisher_4_vars (set --universal --names | string match --regex -- '^_fisher_(?!plugins$).+')
        if ! test -e $fisher_records_file
            echo -n >>$fisher_records_file || return 1

            for plugin in $_fisher_plugins
                set --local files_var _fisher_(string escape --style=var -- $plugin)_files
                set --local name ($url_to_plugin $plugin | $home_to_tilde | $encode)
                set --local files

                for file in $$files_var
                    test -e ($tilde_to_home $file) && set --append files ($home_to_tilde $file | $encode)
                end

                set --query files[1] && string join ' ' -- plugin=$name file=$files
            end >$fisher_records_file
        end

        set --erase --universal $fisher_4_vars
    end

    set --local records (test -e $fisher_records_file && string split \n <$fisher_records_file)

    if ! set --query argv[1]
        fisher --help >&2
        return 2
    end

    set --erase argv[1]

    switch "$cmd"
        case -v --version
            echo 'fisher, version 5.0.0'
        case -h --help
            echo 'Usage: fisher install <plugin>...  Install plugins'
            echo '       fisher list                 List installed plugins'
            echo '       fisher list <regex>         List installed plugins matching a regular expression'
            echo '       fisher update <plugin>...   Update installed plugins'
            echo '       fisher update               Make installed plugins match fish_plugins'
            echo '       fisher remove <plugin>...   Remove installed plugins'
            echo 'Options:'
            echo '       -v, --version               Display version'
            echo '       -h, --help                  Display help'
            echo 'Variables:'
            echo '       fisher_path                 Set the directory where Fisher installs plugins'
            echo 'Examples:'
            echo '       fisher install owner/repo@v2           Pin a plugin to a tag, branch or commit'
            echo '       fisher install example.com/owner/repo  Install from a Gitea or Forgejo server'
            echo '       fisher install owner/monorepo//fish    Install from a subdirectory of a repository'
            echo '       fisher install ~/dotfiles/fish         Install from a local directory'
            echo '       fisher list | fisher remove            Remove every plugin, Fisher included'
        case ls list
            string match --entire --regex --ignore-case -- "$argv[1]" ($plugin_of $records | $decode)
        case install update remove uninstall
            test $cmd = uninstall && set cmd remove

            if set --query fisher_running
                echo "fisher: cannot $cmd while fisher is running" >&2
                return 2
            end

            set --local --export fisher_running

            if test "$cmd" != update && ! set --query argv[1]
                if ! isatty && read --local --null --delimiter \n --array stdin
                    set --append argv (
                        string trim -- $stdin | string match --invert -- ''
                    )
                end

                if ! set --query argv[1]
                    echo "fisher: not enough arguments for command: '$cmd'" >&2
                    return 2
                end
            end

            set --local given_plugins ($url_to_plugin $argv)
            set --local fish_plugins (
                if test -e $fish_plugins_file
                    string trim <$fish_plugins_file |
                        string match --invert -- '' |
                        $url_to_plugin
                end
            )
            set --local old_records $records
            set --local old_plugins ($plugin_of $old_records | $decode)
            set --local remove_plugins
            set --local fetch_plugins
            set --local installed_rows
            set --local updated_rows
            set --local removed_rows
            set --local unchanged_rows
            set --local failed_rows

            if set --local invalid_plugins ($invalid_of $given_plugins)
                printf "fisher: invalid plugin: '%s'\n" $invalid_plugins >&2
                return 2
            end

            if set --local invalid_plugins ($invalid_of $fish_plugins)
                printf "fisher: invalid plugin in fish_plugins: '%s'\n" \
                    $invalid_plugins >&2
                return 2
            end

            if ! set --query argv[1] && ! test -e $fish_plugins_file
                printf "fisher: cannot update, file not found: '%s'\n" \
                    ($home_to_tilde $fish_plugins_file) >&2
                return 2
            end

            if test "$cmd" = install && ! set --query old_plugins[1]
                set --prepend given_plugins $fish_plugins
            end

            for plugins_var in given_plugins fish_plugins
                set --local normalized_plugins

                for plugin in ($tilde_to_home $$plugins_var)
                    if $is_path $plugin
                        if ! $is_absolute $plugin
                            set plugin $PWD/$plugin
                        end

                        set plugin (builtin realpath --no-symlinks $plugin)
                    end

                    if set --local index (contains --index -- ($key_of $plugin) ($key_of $normalized_plugins))
                        set normalized_plugins[$index] $plugin
                    else
                        set --append normalized_plugins $plugin
                    end
                end

                set $plugins_var ($home_to_tilde $normalized_plugins)
            end

            set --local old_plugins_keys ($key_of $old_plugins)
            set --local fish_plugins_keys ($key_of $fish_plugins)

            if ! set --query argv[1]
                set fetch_plugins $fish_plugins

                for plugin in $old_plugins
                    if ! contains -- ($key_of $plugin) $fish_plugins_keys
                        set --append remove_plugins $plugin
                    end
                end
            else if test "$cmd" = install
                for plugin in $given_plugins
                    set --local old_record $old_records[(contains --index -- $plugin $old_plugins)]
                    set --local missing_files

                    for file in ($files_of $old_record | $decode | $tilde_to_home)
                        test -e $file || set --append missing_files $file
                    end

                    if set --query old_record[1] && ! set --query missing_files[1]
                        set --local at ' at '($commit_of $old_record)
                        set --append unchanged_rows "unchanged  $plugin$at (already installed)"
                    else
                        set --append fetch_plugins $plugin
                    end
                end
            else
                for plugin in $given_plugins
                    set --local old_plugin $old_plugins[(contains --index -- ($key_of $plugin) $old_plugins_keys)]

                    if ! set --query old_plugin[1] ||
                            ! contains -- ($ref_of $plugin) '' ($ref_of $old_plugin)
                        set --append failed_rows "failed     $plugin: not installed"
                    else if test "$cmd" = remove
                        set --append remove_plugins $old_plugin
                    else
                        set --append fetch_plugins $old_plugin
                    end
                end
            end

            set --local fish_path (status fish-path)
            test -x "$fish_path" || set fish_path fish

            set --local pending_plugins $remove_plugins $fetch_plugins

            if set --query pending_plugins[1]
                # Change nothing if fisher_records cannot be written
                echo -n >>$fisher_records_file || return 1
            end

            set --local temp (command mktemp -d) || return 1
            set --local pids

            if isatty stderr && set --query fetch_plugins[1]
                if set --query fetch_plugins[2]
                    echo -n 'Fetching '(count $fetch_plugins)' plugins'
                else
                    echo -n 'Fetching 1 plugin'
                end
            end >&2

            for plugin in $fetch_plugins
                set --local source $temp/(contains --index -- $plugin $pending_plugins)

                fisher_path=$fisher_path $fish_path --no-config --command '
                    set source $argv[1]

                    if test -n "$argv[3]"
                        set repo $argv[3]
                        set subdir $argv[4]
                        set ref $argv[5]
                        test -n "$ref" || set ref HEAD

                        if set path (string replace --regex --ignore-case -- "^gitlab\.com/" "" $repo)
                            set name (string split -- / $path)[-1]
                            set url https://gitlab.com/$path/-/archive/$ref/$name-$ref.tar.gz
                        else if string match --quiet -- "*/*/*" $repo
                            set url https://$repo/archive/$ref.tar.gz
                        else
                            set url https://api.github.com/repos/$repo/tarball/$ref
                        end

                        command mkdir $source.tmp

                        command curl \
                            --disable \
                            --location \
                            --netrc-optional \
                            --silent \
                            --dump-header $source.headers \
                            --output $source.tgz \
                            --write-out "%{http_code}\n%{errormsg}" $url 2>/dev/null |
                            read --line http_code curl_error
                        set curl_status $pipestatus[1]

                        if contains -- $http_code 403 429 &&
                                string match \
                                    --quiet \
                                    --ignore-case -- "x-ratelimit-remaining: 0*" <$source.headers
                            echo "cannot download $url (rate limit exceeded)"
                        else if test -n "$http_code" && test $http_code -ge 400
                            echo "cannot download $url (HTTP $http_code)"
                        else if test $curl_status -ne 0
                            echo "cannot download $url ($curl_error)"
                        else if ! command tar \
                                --extract \
                                --gzip \
                                --strip-components=1 \
                                --directory $source.tmp \
                                --file $source.tgz 2>/dev/null
                            echo "cannot extract $url"
                        else if ! test -d $source.tmp/$subdir
                            echo "no such directory"
                        else
                            command ln -s $source.tmp/$subdir $source
                            command gzip -dc $source.tgz |
                                command head -c 1024 |
                                string replace \
                                    --filter \
                                    --regex -- "^pax_global_header.*comment=([0-9a-f]{7}).*" "\$1" >$source.commit
                        end
                    else if command test $argv[2] -ef $fisher_path
                        echo "same directory as fisher_path"
                    else if test -d $argv[2]
                        command ln -s $argv[2] $source
                    else
                        echo "no such directory"
                    end
                ' $source ($parts_of ($tilde_to_home $plugin)) >$source.error &

                set --append pids (jobs --last --pid)
            end

            set --query pids[1] && wait $pids 2>/dev/null

            if isatty stderr && set --query fetch_plugins[1]
                echo -n \r\e\[2K >&2
            end

            for plugin in $pending_plugins
                set --local old_index (contains --index -- ($key_of $plugin) $old_plugins_keys)
                set --local old_plugin $old_plugins[$old_index]
                set --local old_record $old_records[$old_index]
                set --local old_plugin_files ($files_of $old_record | $decode | $tilde_to_home)
                set --local old_plugin_functions ($functions_of $old_plugin_files | $public_of)
                set --local old_plugin_commit ($commit_of $old_record)
                set --local source $temp/(contains --index -- $plugin $pending_plugins)
                set --local source_files $source/{functions,themes,conf.d,completions}/*
                set --local plugin_files (string replace -- $source $fisher_path $source_files)
                set --local plugin_functions ($functions_of $plugin_files | $public_of)
                set --local plugin_commit (test -e $source.commit && string collect <$source.commit)
                set --local changed_files
                set --local conflict_rows
                set --local copied_files
                set --local action
                set --local error

                for file in $plugin_files
                    if ! command --query diff ||
                            ! command diff -r (string replace -- $fisher_path $source $file) $file &>/dev/null
                        set --append changed_files $file
                    end

                    if test -e $file && ! contains -- $file $old_plugin_files
                        set --local note

                        for other_record in $records
                            if contains -- $file ($files_of $other_record | $decode | $tilde_to_home)
                                set note " (owned by "($plugin_of $other_record | $decode)")"
                            end
                        end

                        if set --query note[1] || contains -- $file $changed_files
                            set --append conflict_rows '           '($home_to_tilde $file)"$note"
                        end
                    end
                end

                if contains -- $plugin $remove_plugins
                    set action remove

                    for snippet in ($snippets_of $old_plugin_files)
                        emit {$snippet}_uninstall $old_plugin
                    end
                else if ! set --query plugin_files[1]
                    read error <$source.error || set error 'not a plugin'
                else if set --query conflict_rows[2]
                    set error (count $conflict_rows)' files would be overwritten'
                else if set --query conflict_rows[1]
                    set error '1 file would be overwritten'
                else if test "$plugin" = "$old_plugin" &&
                        ! set --query changed_files[1] &&
                        test "$plugin_files" = "$old_plugin_files"
                    set --local at ' at '$old_plugin_commit

                    if set --query argv[1]
                        set --append unchanged_rows "unchanged  $plugin$at (already up to date)"
                    end
                else if set --query old_plugin[1]
                    set action update
                else
                    set action install
                end

                if set --query action[1]
                    functions --erase ($functions_of $old_plugin_files)

                    for completion in ($completions_of $old_plugin_files)
                        complete --erase --command $completion
                    end

                    if ! command rm -rf $old_plugin_files
                        set error 'cannot remove files'
                    else if set --query plugin_files[1]
                        command mkdir -p $fisher_path/{functions,themes,conf.d,completions}

                        for file in (string replace -- $source/ '' $source_files)
                            if ! test -e $fisher_path/$file
                                set --append copied_files $fisher_path/$file

                                if ! command cp -RLf $source/$file $fisher_path/$file
                                    set error 'cannot copy files'
                                end
                            end
                        end
                    end
                end

                if set --query error[1]
                    command rm -rf $copied_files
                    set --append failed_rows "failed     $plugin: $error" $conflict_rows
                else if test "$action" = remove
                    set --erase records[(contains --index -- $old_record $records)]

                    if test -z "$records"
                        command rm -f $fisher_records_file
                    else
                        string join \n -- $records >$fisher_records_file
                    end

                    set --local at ' at '$old_plugin_commit
                    set --local note ' ('(string join ', ' $old_plugin_functions)')'
                    set --append removed_rows "removed    $old_plugin$at$note"
                else if set --query action[1]
                    set --local name ($encode $plugin)
                    set --local files ($home_to_tilde $plugin_files | $encode)
                    set --local record (string join ' ' -- plugin=$name commit=$plugin_commit file=$files)

                    if test $action = install
                        set --append records $record
                        set --local at ' at '$plugin_commit
                        set --local note ' ('(string join ', ' $plugin_functions)')'
                        set --append installed_rows "installed  $plugin$at$note"
                    else
                        set records[(contains --index -- $old_record $records)] $record
                        set --local changes

                        for function in $plugin_functions
                            if ! contains -- $function $old_plugin_functions
                                set --append changes "added $function"
                            end
                        end

                        for function in $old_plugin_functions
                            if ! contains -- $function $plugin_functions
                                set --append changes "removed $function"
                            end
                        end

                        set --local note ' ('(string join ', ' $changes)')'

                        if test "$old_plugin_commit" = "$plugin_commit"
                            set --local at ' at '$plugin_commit
                            set --append updated_rows "updated    $plugin$at$note"
                        else
                            set --local from ' from '$old_plugin_commit
                            set --local to ' to '$plugin_commit
                            set --append updated_rows "updated    $plugin$from$to$note"
                        end
                    end

                    string join \n -- $records >$fisher_records_file

                    for file in (string match -- '*.fish' $plugin_files)
                        source $file
                        if set --local snippet ($snippets_of $file)
                            emit {$snippet}_$action $plugin
                        end
                    end
                end
            end

            command rm -rf $temp

            if ! test -s $fisher_records_file && ! test -L $fisher_records_file
                command rm -f $fisher_records_file
            end

            for plugin in $remove_plugins
                if set --local index (contains --index -- ($key_of $plugin) ($key_of $fish_plugins))
                    set --erase fish_plugins[$index]
                end
            end

            for plugin in ($plugin_of $records | $decode)
                set --local index (contains --index -- ($key_of $plugin) ($key_of $fish_plugins))

                if ! set --query index[1]
                    set --append fish_plugins $plugin
                else if test "$cmd" = install && contains -- $plugin $given_plugins
                    set fish_plugins[$index] $plugin
                end
            end

            if test -z "$fish_plugins" && ! test -L $fish_plugins_file
                command rm -f $fish_plugins_file
            else
                string join \n -- $fish_plugins >$fish_plugins_file
            end

            set --local rows $installed_rows $updated_rows $removed_rows $unchanged_rows $failed_rows

            if set --query rows[1]
                printf '%s\n' $rows
            else
                echo 'Already up to date with fish_plugins'
            end

            if set --query failed_rows[1]
                return 1
            end
        case '*'
            echo "fisher: unknown command or option: '$cmd' (see fisher -h for usage)" >&2
            return 2
    end
end
