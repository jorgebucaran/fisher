set --local BASENAME --regex -- '[^/]+$'

@echo (fisher --version)

@test "fisher install" (
    fisher install tests/ponyo >/dev/null 
) "$ponyo" = "pyon pyon"

@test "fisher list" (
    fisher list | string match $BASENAME | string join " "
) = "fisher fishtape ponyo"

@test "fisher list regex" (
    fisher list ponyo | string match $BASENAME
) = ponyo

@test "pyon pyon" (fish --command ponyo | string join " ") = "pyon pyon ponyo"

@test "fisher update unchanged" (
    fisher update tests/ponyo >/dev/null
) "$ponyo" = "pyon pyon"

@test "fisher update changed" (
    command touch tests/ponyo/functions/pyon.fish
    fisher update tests/ponyo >/dev/null
    command rm tests/ponyo/functions/pyon.fish
) "$ponyo" = "pyon pyon pyon"

@test fish_plugins (
    string match --regex -- "[^/]+\$" <$__fish_config_dir/fish_plugins | string join " "
) = "fisher fishtape ponyo"

@test "fish_plugins keeps lines" (
    echo \~/nope >>$__fish_config_dir/fish_plugins
    fisher update tests/ponyo >/dev/null
    string match -- \~/nope <$__fish_config_dir/fish_plugins
) = \~/nope

@test "exit status" (
    fisher install tests/ponyo ~/nope >/dev/null 2>&1
    echo $status
) = 1

@test "fisher remove" (
    fisher remove tests/ponyo >/dev/null
) "$ponyo" = ""

@test "has state" -n (
    set --names | string match \*fisher\* | string collect
)
