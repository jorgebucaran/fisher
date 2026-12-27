function fisher --argument-names command --description 'A plugin manager for Fish'
    switch $version
        case '3.1.*' '3.2.*'
            echo "fisher: unsupported Fish version: '$version' (Fisher needs Fish 3.3 or newer)" >&2
            return 2
    end

    set --query fisher_path
    or set --local fisher_path $__fish_config_dir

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
    set --local key_of string replace --regex -- "^$plugin_regex\z" '$1\L$2\E$3'
    status test-feature regex-easyesc
    or set key_of[-1] '$1\\\\L$2\\\\E$3'

    set --local ref_of string replace --regex -- "^$plugin_regex\z" '$5'
    set --local parts_of string replace --regex -- "^$plugin_regex\z" '$1\n$2\n$4\n$5'
    set --local lines_of string match --regex -- '\S(?:.*\S)?'
    set --local url_to_plugin string replace --regex --ignore-case -- '^(?:https://)?(?:github\.com/)?(.)' '$1'
    set --local tilde_to_home string replace --regex -- '^~' ~
    set --local home_to_tilde string replace --regex -- '^'(string escape --style=regex -- ~)'/' '~/'

    set --local functions_of string match --regex -- '(?<=/functions/)[^/]+(?=\.fish$)'
    set --local public_of string match --invert -- '_*'
    set --local snippets_of string match --regex -- '(?<=/conf\.d/)[^/]+(?=\.fish$)'
    set --local completions_of string match --regex -- '(?<=/completions/)[^/]+(?=\.fish$)'

    set --local where string match --entire --regex
    set --local index_of contains --index --
    set --local to_line string join ' ' --
    set --local encode string escape --style=url --
    set --local decode string unescape --style=url --
    set --local plugin_of string match --regex -- '(?<=plugin=)\S+'
    set --local commit_of string match --regex -- '(?<=commit=)\S+'
    set --local files_of string match --all --regex -- '(?<=file=)\S+'
    set --local action_of string match --regex -- '(?<=action=)\S+'
    set --local source_of string match --regex -- '(?<=source=)\S+'
    set --local error_of string match --regex -- '(?<=error=)\S+'
    set --local conflicts_of string match --all --regex -- '(?<=conflict=)\S+'

    if set --local fisher_4_vars (set --universal --names | $where '^_fisher_(?!plugins$)')
        if not test -e $fisher_records_file
            for plugin in $_fisher_plugins
                set --local files_var _fisher_(string escape --style=var -- $plugin)_files
                set --local name ($url_to_plugin $plugin | $home_to_tilde | $encode)
                set --local files

                for file in $$files_var
                    test -e ($tilde_to_home $file)
                    and set --append files ($home_to_tilde $file | $encode)
                end

                set --query files[1]
                and $to_line plugin=$name file=$files
            end >$fisher_records_file
        end

        set --erase --universal $fisher_4_vars
    end

    set --local records (
        test -e $fisher_records_file
        and string split \n <$fisher_records_file
    )

    if not set --query argv[1]
        fisher --help >&2
        return 2
    end

    set --erase argv[1]

    switch "$command"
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
            echo '       -n, --dry-run               Show what would change, but do not change anything'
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
            string match \
                --entire \
                --regex \
                --ignore-case -- "$argv[1]" ($plugin_of $records | $decode)
        case install update remove uninstall
            test $command = uninstall
            and set command remove

            if set --query fisher_running
                echo "fisher: cannot $command while fisher is running" >&2
                return 2
            end

            set --local --export fisher_running

            argparse --name=fisher n/dry-run -- $argv
            or return 2

            if test $command != update
                and not set --query argv[1]
                if not isatty
                    and read --local --null --delimiter \n --array stdin
                    set argv ($lines_of $stdin)
                end

                if not set --query argv[1]
                    echo "fisher: not enough arguments for command: '$command'" >&2
                    return 2
                end
            end

            set --local given_plugins ($url_to_plugin $argv)
            set --local fish_plugins (
                test -e $fish_plugins_file
                and $lines_of <$fish_plugins_file | $url_to_plugin
            )
            set --local old_records $records
            set --local old_plugins ($plugin_of $old_records | $decode)
            set --local results

            if set --local invalid_plugins ($invalid_of $given_plugins)
                printf "fisher: invalid plugin: '%s'\n" $invalid_plugins >&2
                return 2
            end

            if set --local invalid_plugins ($invalid_of $fish_plugins)
                printf "fisher: invalid plugin in fish_plugins: '%s'\n" $invalid_plugins >&2
                return 2
            end

            if not set --query argv[1]
                and not test -e $fish_plugins_file
                printf "fisher: cannot update, file not found: '%s'\n" \
                    ($home_to_tilde $fish_plugins_file) >&2
                return 2
            end

            if test $command = install
                and not set --query old_plugins[1]
                set --prepend given_plugins $fish_plugins
            end

            for plugins_var in given_plugins fish_plugins
                set --local normalized_plugins (
                    for plugin in ($tilde_to_home $$plugins_var)
                        switch $plugin
                            case '/*'
                                builtin realpath --no-symlinks $plugin
                            case '.*'
                                builtin realpath --no-symlinks $PWD/$plugin
                            case '*'
                                echo $plugin
                        end
                    end
                )
                set --local unique_plugins

                for plugin in $normalized_plugins
                    if set --local index ($index_of ($key_of $plugin) ($key_of $unique_plugins))
                        set unique_plugins[$index] $plugin
                    else
                        set --append unique_plugins $plugin
                    end
                end

                set $plugins_var ($home_to_tilde $unique_plugins)
            end

            set --local old_plugins_keys ($key_of $old_plugins)
            set --local fish_plugins_keys ($key_of $fish_plugins)

            set --local draft (
                switch ($to_line $command $argv)
                    case 'install *'
                        for plugin in $given_plugins
                            set --local old_record $old_records[($index_of $plugin $old_plugins)]
                            set --local old_files ($files_of $old_record | $decode | $tilde_to_home)
                            set --local missing_file (
                                for file in $old_files
                                    if not test -e $file
                                        echo $file
                                        break
                                    end
                                end
                            )

                            if set --query old_files[1]
                                and not set --query missing_file[1]
                                $to_line action=keep plugin=($encode $plugin)
                            else
                                $to_line action=fetch plugin=($encode $plugin)
                            end
                        end
                    case 'update *' 'remove *'
                        for plugin in $given_plugins
                            set --local old_plugin $old_plugins[($index_of ($key_of $plugin) $old_plugins_keys)]
                            set --local allowed_refs '' ($ref_of $old_plugin)

                            if not set --query old_plugin[1]
                                or not contains -- ($ref_of $plugin) $allowed_refs
                                $to_line \
                                    action=fail \
                                    plugin=($encode $plugin) \
                                    error=($encode 'not installed')
                            else if test $command = remove
                                $to_line action=remove plugin=($encode $old_plugin)
                            else
                                $to_line action=fetch plugin=($encode $old_plugin)
                            end
                        end
                    case update
                        for plugin in $old_plugins
                            if not contains -- ($key_of $plugin) $fish_plugins_keys
                                $to_line action=remove plugin=($encode $plugin)
                            end
                        end

                        for plugin in $fish_plugins
                            $to_line action=fetch plugin=($encode $plugin)
                        end
                end
            )

            set --local temp_dir (command mktemp -d)
            or return 1

            set --local fish_dirs functions themes conf.d completions

            set --local new_records (
                set --local plugins ($plugin_of ($where action=fetch $draft) | $decode)
                set --local urls (
                    for plugin in $plugins
                        $parts_of $plugin | read --local --line path repo subdir ref
                        test -n "$ref"
                        or set ref HEAD

                        if set --local project (string replace --regex --ignore-case -- '^gitlab\.com/' '' $repo)
                            set --local name (string split -- / $project)[-1]
                            echo https://gitlab.com/$project/-/archive/$ref/$name-$ref.tar.gz
                        else if string match --quiet -- '*/*/*' $repo
                            echo https://$repo/archive/$ref.tar.gz
                        else if test -n "$repo"
                            echo https://api.github.com/repos/$repo/tarball/$ref
                        else
                            echo
                        end
                    end
                )
                set --local pids

                for plugin in $plugins
                    set --local index ($index_of $plugin $plugins)
                    set --local source $temp_dir/$index
                    set --local url $urls[$index]
                    test -n "$url"
                    or continue

                    command curl \
                        --disable \
                        --location \
                        --netrc-optional \
                        --silent \
                        --dump-header $source.headers \
                        --output $source.tgz \
                        --write-out '%{http_code}\n%{errormsg}' $url \
                        >$source.result 2>/dev/null &

                    set --append pids $last_pid
                end

                if isatty stderr
                    and set --query pids[1]
                    if set --query pids[2]
                        echo -n 'Fetching '(count $pids)' plugins'
                    else
                        echo -n 'Fetching 1 plugin'
                    end
                end >&2

                set --query pids[1]
                and wait $pids

                if isatty stderr
                    and set --query pids[1]
                    echo -n \r\e\[2K >&2
                end

                for plugin in $plugins
                    set --local index ($index_of $plugin $plugins)
                    set --local source $temp_dir/$index
                    set --local url $urls[$index]
                    set --local commit
                    set --local error

                    $parts_of ($tilde_to_home $plugin) | read --local --line path repo subdir ref

                    if test -n "$path"
                        if command test $path -ef $fisher_path
                            set error 'same directory as fisher_path'
                        else if test -d $path
                            command ln -s $path $source
                        else
                            set error 'no such directory'
                        end
                    else
                        read --local --line http_code curl_error <$source.result
                        command mkdir $source.tmp

                        if contains -- "$http_code" 403 429
                            and string match \
                                --quiet \
                                --ignore-case -- 'x-ratelimit-remaining: 0*' \
                                <$source.headers
                            set error "cannot download $url (rate limit exceeded)"
                        else if test -n "$http_code"
                            and test $http_code -ge 400
                            set error "cannot download $url (HTTP $http_code)"
                        else if test "$http_code" != 200
                            or test -n "$curl_error"
                            set error "cannot download $url ($curl_error)"
                        else if not command tar \
                                --extract \
                                --gzip \
                                --strip-components=1 \
                                --directory $source.tmp \
                                --file $source.tgz 2>/dev/null
                            set error "cannot extract $url"
                        else if not test -d $source.tmp/$subdir
                            set error 'no such directory'
                        else
                            command ln -s $source.tmp/$subdir $source
                            set commit (
                                command gzip -dc $source.tgz |
                                    command head -c 1024 |
                                    string replace \
                                        --filter \
                                        --regex -- '^pax_global_header.*comment=([0-9a-f]{7}).*' '$1'
                            )
                        end
                    end

                    set --local source_files $source/$fish_dirs/*

                    $to_line \
                        plugin=($encode $plugin) \
                        source=($encode $source) \
                        commit=$commit \
                        error=($encode $error) \
                        file=(string replace -- $source/ '' $source_files | $encode)
                end
            )

            set --local plan (
                set --local remove_plugins ($plugin_of ($where action=remove $draft) | $decode)

                $where --invert action=fetch $draft

                for new_record in $new_records
                    set --local plugin ($plugin_of $new_record | $decode)
                    set --local source ($source_of $new_record | $decode)
                    set --local old_record $old_records[($index_of ($key_of $plugin) $old_plugins_keys)]
                    set --local old_plugin ($plugin_of $old_record | $decode)
                    set --local old_files ($files_of $old_record | $decode | $tilde_to_home)
                    set --local files $fisher_path/($files_of $new_record | $decode)
                    set --local error (
                        if not set --query files[1]
                            $error_of $new_record | $decode
                            or echo 'not a plugin'
                        end
                    )
                    set --local changed_files (
                        for file in $files
                            set --local source_file (string replace -- $fisher_path $source $file)

                            if not command --query diff
                                or not command diff -r $source_file $file &>/dev/null
                                echo $file
                            end
                        end
                    )
                    set --local conflicts (
                        for file in $files
                            contains -- $file $old_files
                            and continue

                            set --local record (
                                string match -- '* file='($home_to_tilde $file | $encode)' *' $old_records' '
                            )
                            set --local owner ($plugin_of $record | $decode)
                            set --local note (
                                for other in $new_records
                                    set --local other_dir ($source_of $other | $decode)

                                    if test "$other" != "$new_record"
                                        and test -e (string replace -- $fisher_path $other_dir $file)
                                        echo ' (also in '($plugin_of $other | $decode)')'
                                        break
                                    end
                                end
                            )

                            if set --query owner[1]
                                and not contains -- $owner $remove_plugins
                                echo ($home_to_tilde $file)" (owned by $owner)"
                            else if set --query note[1]
                                echo ($home_to_tilde $file)$note
                            else if not set --query owner[1]
                                and test -e $file
                                and contains -- $file $changed_files
                                $home_to_tilde $file
                            end
                        end
                    )

                    if set --query error[1]
                        or set --query conflicts[1]
                        $to_line \
                            action=fail \
                            plugin=($encode $plugin) \
                            error=($encode $error) \
                            conflict=($encode $conflicts)
                    else if test "$plugin" = "$old_plugin"
                        and not set --query changed_files[1]
                        and test "$files" = "$old_files"
                        $to_line action=keep plugin=($encode $plugin)
                    else
                        set --local action install
                        set --query old_record[1]
                        and set action update

                        $to_line \
                            action=$action \
                            plugin=($encode $plugin) \
                            source=($encode $source) \
                            commit=($commit_of $new_record) \
                            file=($home_to_tilde $files | $encode)
                    end
                end
            )

            if set --query _flag_dry_run
                set results $plan
            else
                set --local stuck_files

                for step in $plan
                    set --local action ($action_of $step)

                    if contains -- $action keep fail
                        set --append results $step
                        continue
                    end

                    set --local plugin ($plugin_of $step | $decode)
                    set --local source ($source_of $step | $decode)
                    set --local files ($files_of $step | $decode | $tilde_to_home)
                    set --local old_record $old_records[($index_of ($key_of $plugin) $old_plugins_keys)]
                    set --local old_files ($files_of $old_record | $decode | $tilde_to_home)
                    set --local copied_files
                    set --local error

                    for file in $files
                        contains -- $file $stuck_files
                        and set error 'cannot copy files'
                    end

                    if not set --query error[1]
                        if test $action = remove
                            for snippet in ($snippets_of $old_files)
                                emit {$snippet}_uninstall $plugin
                            end
                        end

                        functions --erase ($functions_of $old_files)

                        for completion in ($completions_of $old_files)
                            complete --erase --command $completion
                        end

                        if not command rm -rf $old_files
                            set error 'cannot remove files'
                            test $action = remove
                            and set --append stuck_files $old_files
                        else if set --query files[1]
                            command mkdir -p $fisher_path/$fish_dirs

                            for file in $files
                                if not test -e $file
                                    set --append copied_files $file

                                    if not command cp -RL (string replace -- $fisher_path $source $file) $file
                                        set error 'cannot copy files'
                                    end
                                end
                            end
                        end
                    end

                    if set --query error[1]
                        command rm -rf $copied_files
                        set --append results (
                            $to_line \
                                action=fail \
                                plugin=($encode $plugin) \
                                error=($encode $error)
                        )
                    else
                        if test $action = remove
                            set --erase records[($index_of $old_record $records)]
                        else
                            set --local record (
                                $to_line \
                                    plugin=($plugin_of $step) \
                                    commit=($commit_of $step) \
                                    file=($files_of $step)
                            )

                            if test $action = update
                                set records[($index_of $old_record $records)] $record
                            else
                                set --append records $record
                            end
                        end

                        if test -z "$records"
                            command rm -f $fisher_records_file
                        else
                            string join \n -- $records >$fisher_records_file
                        end

                        set --append results $step
                    end
                end

                for step in ($where 'action=install|action=update' $results)
                    for file in (string match -- '*.fish' ($files_of $step | $decode | $tilde_to_home))
                        source $file
                    end
                end

                for step in ($where 'action=install|action=update' $results)
                    for snippet in ($snippets_of ($files_of $step | $decode | $tilde_to_home))
                        emit {$snippet}_($action_of $step) ($plugin_of $step | $decode)
                    end
                end

                for plugin in ($plugin_of ($where action=remove $results) | $decode)
                    if set --local index ($index_of ($key_of $plugin) ($key_of $fish_plugins))
                        set --erase fish_plugins[$index]
                    end
                end

                for plugin in ($plugin_of $records | $decode)
                    set --local index ($index_of ($key_of $plugin) ($key_of $fish_plugins))

                    if not set --query index[1]
                        set --append fish_plugins $plugin
                    else if test $command = install
                        and contains -- $plugin $given_plugins
                        set fish_plugins[$index] $plugin
                    end
                end

                if test -z "$fish_plugins"
                    and not test -L $fish_plugins_file
                    command rm -f $fish_plugins_file
                else
                    string join \n -- $fish_plugins >$fish_plugins_file
                end
            end

            command rm -rf $temp_dir

            set --local actions install update remove keep fail
            set --local words (
                if set --query _flag_dry_run
                    string pad --right -- 'would install' 'would update' 'would remove' unchanged 'would fail'
                else
                    string pad --right -- installed updated removed unchanged failed
                end
            )
            set --local indent (string repeat --count (math (string length -- $words[1]) + 2) ' ')

            set --local report (
                for action in $actions
                    set --local word $words[($index_of $action $actions)]

                    for step in ($where action=$action $results)
                        set --local plugin ($plugin_of $step | $decode)
                        set --local old_record $old_records[($index_of ($key_of $plugin) $old_plugins_keys)]
                        set --local old_commit ($commit_of $old_record)
                        set --local old_functions ($functions_of ($files_of $old_record | $decode) | $public_of)
                        set --local commit ($commit_of $step)
                        set --local functions ($functions_of ($files_of $step | $decode) | $public_of)
                        set --local conflicts ($conflicts_of $step | $decode)

                        switch $action
                            case install
                                $to_line "$word  $plugin" 'at '$commit '('(string join ', ' $functions)')'
                            case update
                                set --local changes (
                                    for function in $functions
                                        if not contains -- $function $old_functions
                                            echo "added $function"
                                        end
                                    end

                                    for function in $old_functions
                                        if not contains -- $function $functions
                                            echo "removed $function"
                                        end
                                    end
                                )

                                if test "$old_commit" = "$commit"
                                    $to_line "$word  $plugin" 'at '$commit '('(string join ', ' $changes)')'
                                else
                                    $to_line "$word  $plugin" \
                                        'from '$old_commit 'to '$commit '('(string join ', ' $changes)')'
                                end
                            case remove
                                $to_line "$word  $plugin" 'at '$old_commit '('(string join ', ' $old_functions)')'
                            case keep
                                set --query argv[1]
                                or continue

                                if test $command = install
                                    $to_line "$word  $plugin" 'at '$old_commit '(already installed)'
                                else
                                    $to_line "$word  $plugin" 'at '$old_commit '(already up to date)'
                                end
                            case fail
                                set --local error (
                                    if set --query conflicts[2]
                                        echo (count $conflicts)' files would be overwritten'
                                    else if set --query conflicts[1]
                                        echo '1 file would be overwritten'
                                    else
                                        $error_of $step | $decode
                                    end
                                )
                                printf '%s\n' "$word  $plugin: $error" $indent$conflicts
                        end
                    end
                end
            )

            if set --query report[1]
                printf '%s\n' $report
            else
                echo 'Already up to date with fish_plugins'
            end

            if $where --quiet action=fail $results
                return 1
            end
        case '*'
            echo "fisher: unknown command or option: '$command' (see fisher -h for usage)" >&2
            return 2
    end
end
