function fisher --argument-names command --description 'A plugin manager for Fish'
    switch $version
        case '3.1.*' '3.2.*'
            echo "fisher: unsupported Fish version: '$version' (Fisher needs Fish 3.3 or newer)" >&2
            return 2
    end

    set --query fisher_path
    or set --local fisher_path $__fish_config_dir

    set --local fish_dirs functions themes conf.d completions
    set --local fish_plugins_file $__fish_config_dir/fish_plugins
    set --local fisher_records_file $__fish_config_dir/fisher_records

    set --local segment_regex '[^/@\s]+'
    set --local ref_regex '\S+'
    set --local subdirectory_regex "$segment_regex(?:/$segment_regex)*"
    set --local repository_regex "(?![.~])$segment_regex(?:/$segment_regex)+"
    set --local name_regex "($repository_regex)(//($subdirectory_regex))?"
    set --local path_regex '(?:/|\.|~/)(?:.*\S)?'
    set --local plugin_regex "(?:($path_regex)|$name_regex(?:@($ref_regex))?)"

    status test-feature regex-easyesc
    and set --local key_template '$1\L$2\E$3'
    or set --local key_template '$1\\\\L$2\\\\E$3'

    set --local invalid_of string match --invert --regex -- "^$plugin_regex\z"
    set --local key_of string replace --regex -- "^$plugin_regex\z" $key_template
    set --local ref_of string replace --regex -- "^$plugin_regex\z" '$5'
    set --local parts_of string replace --regex -- "^$plugin_regex\z" '$1\n$2\n$4\n$5'
    set --local lines_of string match --regex -- '\S(?:.*\S)?'
    set --local url_to_plugin string replace --regex --ignore-case -- '^(?:https://)?(?:github\.com/)?(.)' '$1'
    set --local tilde_to_home string replace --regex -- '^~' ~
    set --local home_to_tilde string replace --regex -- '^'(string escape --style=regex -- ~)'/' '~/'
    set --local fisher_path_to string replace -- $fisher_path

    set --local functions_of string match --regex -- '(?<=/functions/)[^/]+(?=\.fish$)'
    set --local public_of string match --invert -- '_*'
    set --local snippets_of string match --regex -- '(?<=/conf\.d/)[^/]+(?=\.fish$)'
    set --local completions_of string match --regex -- '(?<=/completions/)[^/]+(?=\.fish$)'
    set --local scripts_of string match -- '*.fish'

    set --local from string join \n --
    set --local where string match --entire --regex
    set --local index_of contains --index --
    set --local to_line string join ' ' --
    set --local encode string escape --style=url --
    set --local decode string unescape --style=url --
    set --local plugin_of string match --regex -- '(?<=\bplugin=)\S+'
    set --local commit_of string match --regex -- '(?<=\bcommit=)\S+'
    set --local files_of string match --all --regex -- '(?<=\bfile=)\S+'
    set --local action_of string match --regex -- '(?<=\baction=)\S+'
    set --local source_of string match --regex -- '(?<=\bsource=)\S+'
    set --local error_of string match --all --regex -- '(?<=\berror=)\S+'
    set --local old_commit_of string match --regex -- '(?<=\bold_commit=)\S+'
    set --local old_files_of string match --all --regex -- '(?<=\bold_file=)\S+'
    set --local record_of string match --regex -- 'plugin=.*'

    if set --local fisher_4_vars (set --universal --names | $where '^_fisher_(?!plugins$)')
        if not test -e $fisher_records_file
            for plugin in $_fisher_plugins
                set --local files_var _fisher_(string escape --style=var -- $plugin)_files
                set --local name ($url_to_plugin $plugin | $home_to_tilde | $encode)
                set --local files (
                    for file in $$files_var
                        test -e ($tilde_to_home $file)
                        and $home_to_tilde $file | $encode
                    end
                )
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
            $plugin_of $records | $decode | $where --ignore-case -- "$argv[1]"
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

            if contains -- $command install remove
                and not set --query argv[1]
                and not isatty
                read --local --null --delimiter \n --array stdin
                set argv ($lines_of $stdin)
            end

            set --local given_plugins ($url_to_plugin $argv)
            set --local fish_plugins (
                test -e $fish_plugins_file
                and $lines_of <$fish_plugins_file | $url_to_plugin
            )
            set --local old_records $records
            set --local old_plugins ($plugin_of $old_records | $decode)
            set --local usage_error (
                if contains -- $command install remove
                    and not set --query argv[1]
                    echo "not enough arguments for command: '$command'"
                else if set --local invalid_plugins ($invalid_of $given_plugins)
                    printf "invalid plugin: '%s'\n" $invalid_plugins
                else if set --local invalid_plugins ($invalid_of $fish_plugins)
                    printf "invalid plugin in fish_plugins: '%s'\n" $invalid_plugins
                else if not set --query argv[1]
                    and not test -e $fish_plugins_file
                    printf "cannot update, file not found: '%s'\n" ($home_to_tilde $fish_plugins_file)
                end
            )

            if set --query usage_error[1]
                printf 'fisher: %s\n' $usage_error >&2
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

            set --local old_records_map ($key_of $old_plugins)
            set --local fish_plugins_keys ($key_of $fish_plugins)

            set --local draft (
                switch ($to_line $command $argv)
                    case 'install *'
                        for plugin in $given_plugins
                            set --local old_record $old_records[($index_of $plugin $old_plugins)]
                            set --local missing_file (
                                for file in ($files_of $old_record | $decode | $tilde_to_home)
                                    if not test -e $file
                                        echo $file
                                        break
                                    end
                                end
                            )

                            if set --query old_record[1]
                                and not set --query missing_file[1]
                                $to_line action=keep $old_record
                            else
                                $to_line action=fetch plugin=($encode $plugin)
                            end
                        end
                    case 'update *' 'remove *'
                        for plugin in $given_plugins
                            set --local old_record $old_records[($index_of ($key_of $plugin) $old_records_map)]
                            set --local old_plugin ($plugin_of $old_record | $decode)
                            set --local allowed_refs '' ($ref_of $old_plugin)

                            if not set --query old_plugin[1]
                                or not contains -- ($ref_of $plugin) $allowed_refs
                                $to_line \
                                    action=fail \
                                    error=($encode 'not installed') \
                                    plugin=($encode $plugin)
                            else if test $command = remove
                                $to_line action=remove $old_record
                            else
                                $to_line action=fetch plugin=($encode $old_plugin)
                            end
                        end
                    case update
                        for old_record in $old_records
                            contains -- ($key_of ($plugin_of $old_record | $decode)) $fish_plugins_keys
                            or $to_line action=remove $old_record
                        end

                        for plugin in $fish_plugins
                            $to_line action=fetch plugin=($encode $plugin)
                        end
                end
            )

            set --local temp_dir (command mktemp -d)
            or return 1

            set --local manifest (
                set --local plugins ($from $draft | $where action=fetch | $plugin_of | $decode)
                set --local urls (
                    for plugin in $plugins
                        $parts_of $plugin | read --local --line path repo subdir ref
                        test -n "$ref"
                        or set ref HEAD

                        switch (string lower -- $repo)
                            case 'gitlab.com/*'
                                set --local project (string split --max 1 -- / $repo)[2]
                                set --local name (string split -- / $project)[-1]
                                echo https://gitlab.com/$project/-/archive/$ref/$name-$ref.tar.gz
                            case '*/*/*'
                                echo https://$repo/archive/$ref.tar.gz
                            case '*/*'
                                echo https://api.github.com/repos/$repo/tarball/$ref
                            case '*'
                                echo
                        end
                    end
                )
                set --local pids (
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

                        echo $last_pid
                    end
                )

                if set --query pids[1]
                    if isatty stderr
                        if test (count $pids) -eq 1
                            echo -n 'Fetching 1 plugin'
                        else
                            echo -n 'Fetching '(count $pids)' plugins'
                        end
                    end >&2

                    wait $pids

                    isatty stderr
                    and echo -n \r\e\[2K >&2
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

                    set --local files $source/$fish_dirs/*

                    string match --quiet --regex -- \n $files
                    and set error 'newline in a file name'

                    if set --query error[1]
                        $to_line \
                            plugin=($encode $plugin) \
                            source=($encode $source) \
                            error=($encode $error)
                    else
                        $to_line \
                            plugin=($encode $plugin) \
                            source=($encode $source) \
                            commit=$commit \
                            file=(string replace -- $source/ '' $files | $encode)
                    end
                end
            )
            set --local plan (
                $from $draft | $where --invert action=fetch

                set --local outbound_steps ($from $draft | $where action=remove)

                for record in $manifest
                    set --local plugin ($plugin_of $record | $decode)
                    set --local source ($source_of $record | $decode)
                    set --local old_record $old_records[($index_of ($key_of $plugin) $old_records_map)]
                    set --local old_plugin ($plugin_of $old_record | $decode)
                    set --local old_files ($files_of $old_record | $decode | $tilde_to_home)
                    set --local files $fisher_path/($files_of $record | $decode)
                    set --local changed_files (
                        for file in $files
                            if not command --query diff
                                or not command diff -r ($fisher_path_to $source $file) $file &>/dev/null
                                echo $file
                            end
                        end
                    )
                    set --local conflicts (
                        for file in $files
                            contains -- $file $old_files
                            and continue

                            set --local owner (
                                for other in $old_records
                                    contains -- $file ($files_of $other | $decode | $tilde_to_home)
                                    and $plugin_of $other | $decode
                                end
                            )
                            set --local rival (
                                for other in $manifest
                                    test "$other" = "$record"
                                    and continue

                                    if test -e ($fisher_path_to ($source_of $other | $decode) $file)
                                        $plugin_of $other | $decode
                                        break
                                    end
                                end
                            )

                            if set --query owner[1]
                                and not contains -- $owner ($plugin_of $outbound_steps | $decode)
                                echo ($home_to_tilde $file)" (owned by $owner)"
                            else if set --query rival[1]
                                echo ($home_to_tilde $file)" (also in $rival)"
                            else if not set --query owner[1]
                                and test -e $file
                                and contains -- $file $changed_files
                                $home_to_tilde $file
                            end
                        end
                    )

                    set --local error (
                        if not set --query files[1]
                            $error_of $record | $decode
                            or echo 'not a plugin'
                        else if test (count $conflicts) -eq 1
                            printf '%s\n' '1 file would be overwritten' $conflicts
                        else if set --query conflicts[1]
                            printf '%s\n' (count $conflicts)' files would be overwritten' $conflicts
                        end
                    )

                    if set --query error[1]
                        $to_line \
                            action=fail \
                            error=($encode $error) \
                            plugin=($encode $plugin)
                    else if test "$plugin" = "$old_plugin"
                        and not set --query changed_files[1]
                        and test "$files" = "$old_files"
                        $to_line action=keep $old_record
                    else if set --query old_record[1]
                        $to_line \
                            action=change \
                            source=($encode $source) \
                            old_commit=($commit_of $old_record) \
                            old_file=($files_of $old_record) \
                            plugin=($encode $plugin) \
                            commit=($commit_of $record) \
                            file=($home_to_tilde $files | $encode)
                    else
                        $to_line \
                            action=add \
                            source=($encode $source) \
                            plugin=($encode $plugin) \
                            commit=($commit_of $record) \
                            file=($home_to_tilde $files | $encode)
                    end
                end
            )
            set --local results $plan

            if not set --query _flag_dry_run
                for step in ($from $plan | $where action=remove)
                    for snippet in ($files_of $step | $decode | $snippets_of)
                        emit {$snippet}_uninstall ($plugin_of $step | $decode)
                    end
                end

                set results (
                    set --local stuck_steps
                    set --local failure_of string replace \
                        --regex -- ".*?(?<file>/.+?)'?: (?<reason>.+)" '$file ($reason)'

                    for step in $plan
                        set --local error

                        switch ($action_of $step)
                            case remove
                                set --local files ($files_of $step | $decode | $tilde_to_home)

                                if not set --local output (command rm -rf $files 2>&1)
                                    set error 'cannot remove files' ($failure_of $output | $home_to_tilde)
                                    set --append stuck_steps $step
                                end
                            case add change
                                set --local source ($source_of $step | $decode)
                                set --local old_files ($old_files_of $step | $decode | $tilde_to_home)
                                set --local files ($files_of $step | $decode | $tilde_to_home)
                                set --local conflicts (
                                    for stuck_step in $stuck_steps
                                        set --local owner ($plugin_of $stuck_step | $decode)

                                        for file in ($files_of $stuck_step)
                                            contains -- $file ($files_of $step)
                                            and echo ($decode $file)" (owned by $owner)"
                                        end
                                    end
                                )

                                if set --query conflicts[1]
                                    set error 'cannot copy files' $conflicts
                                else if not set --local output (command rm -rf $old_files 2>&1)
                                    set error 'cannot remove files' ($failure_of $output | $home_to_tilde)
                                else if not set --local output (command mkdir -p $fisher_path 2>&1)
                                    or not set --local output (command mkdir -p $fisher_path/$fish_dirs 2>&1)
                                    set error 'cannot create directories' ($failure_of $output | $home_to_tilde)
                                else
                                    set --local new_files (
                                        for file in $files
                                            test -e $file
                                            or echo $file
                                        end
                                    )
                                    set --local failures (
                                        for file in $new_files
                                            command cp -RL ($fisher_path_to $source $file) $file
                                        end 2>&1 | $failure_of | $home_to_tilde
                                    )

                                    if set --query failures[1]
                                        command rm -rf $new_files
                                        set error 'cannot copy files' $failures
                                    end
                                end
                        end

                        if set --query error[1]
                            $to_line action=fail error=($encode $error) ($record_of $step)
                        else
                            echo $step
                        end
                    end
                )

                set --local results_map ($key_of ($plugin_of $results | $decode))
                set --local records (
                    for old_record in $old_records
                        set --local plugin ($plugin_of $old_record | $decode)
                        set --local step $results[($index_of ($key_of $plugin) $results_map)]

                        switch ($action_of $step)
                            case change
                                $record_of $step
                            case remove
                            case '*'
                                echo $old_record
                        end
                    end

                    $from $results | $where action=add | $record_of
                )

                set --local fish_plugins (
                    for plugin in $fish_plugins
                        set --local step $results[($index_of ($key_of $plugin) $results_map)]

                        switch ($to_line $command ($action_of $step))
                            case '* remove'
                            case 'install add' 'install change' 'install keep'
                                $plugin_of $step | $decode
                            case '*'
                                echo $plugin
                        end
                    end

                    for plugin in ($plugin_of $records | $decode)
                        contains -- ($key_of $plugin) $fish_plugins_keys
                        or echo $plugin
                    end
                )

                if set --query records[1]
                    string join \n -- $records >$fisher_records_file
                else
                    command rm -f $fisher_records_file
                end

                if set --query fish_plugins[1]
                    or test -L $fish_plugins_file
                    string join \n -- $fish_plugins >$fish_plugins_file
                else
                    command rm -f $fish_plugins_file
                end

                set --local old_files (
                    $from $results | $where action=remove | $files_of | $decode
                    $old_files_of $results | $decode
                )
                set --local inbound_steps ($from $results | $where 'action=add|action=change')

                functions --erase ($functions_of $old_files)
                complete --erase --command=($completions_of $old_files)

                for file in ($files_of $inbound_steps | $decode | $scripts_of | $tilde_to_home)
                    source $file
                end

                for step in $inbound_steps
                    for snippet in ($files_of $step | $decode | $snippets_of)
                        switch ($action_of $step)
                            case add
                                emit {$snippet}_install ($plugin_of $step | $decode)
                            case change
                                emit {$snippet}_update ($plugin_of $step | $decode)
                        end
                    end
                end
            end

            command rm -rf $temp_dir

            set --local actions add change remove keep fail
            set --local words (
                if set --query _flag_dry_run
                    string pad --right -- 'would install' 'would update' 'would remove' unchanged 'would fail'
                else
                    string pad --right -- installed updated removed unchanged failed
                end
            )

            set --local report (
                for action in $actions
                    set --local word $words[($index_of $action $actions)]

                    for step in ($from $results | $where action=$action)
                        set --local plugin ($plugin_of $step | $decode)
                        set --local commit ($commit_of $step)
                        set --local functions ($files_of $step | $decode | $functions_of | $public_of)

                        switch $action
                            case add remove
                                $to_line "$word  $plugin" 'at '$commit '('(string join ', ' $functions)')'
                            case change
                                set --local old_commit ($old_commit_of $step)
                                set --local old_functions (
                                    $old_files_of $step | $decode | $functions_of | $public_of
                                )
                                set --local changes (
                                    for function in $functions
                                        contains -- $function $old_functions
                                        or echo "added $function"
                                    end

                                    for function in $old_functions
                                        contains -- $function $functions
                                        or echo "removed $function"
                                    end
                                )

                                if test "$old_commit" = "$commit"
                                    $to_line "$word  $plugin" 'at '$commit '('(string join ', ' $changes)')'
                                else
                                    $to_line "$word  $plugin" \
                                        'from '$old_commit 'to '$commit '('(string join ', ' $changes)')'
                                end
                            case keep
                                set --query argv[1]
                                or continue

                                if test $command = install
                                    $to_line "$word  $plugin" 'at '$commit '(already installed)'
                                else
                                    $to_line "$word  $plugin" 'at '$commit '(already up to date)'
                                end
                            case fail
                                set --local error ($error_of $step | $decode)
                                set --local indent (string repeat --count (string length -- "$word  ") ' ')
                                printf '%s\n' "$word  $plugin: $error[1]" $indent$error[2..]
                        end
                    end
                end
            )

            if set --query report[1]
                printf '%s\n' $report
            else
                echo 'Already up to date with fish_plugins'
            end

            if contains -- fail ($action_of $results)
                return 1
            end

        case '*'
            echo "fisher: unknown command or option: '$command' (see fisher -h for usage)" >&2
            return 2
    end
end
