# PreToolUse hook:
#   - Bash: git push のブランチ名を検査する
#   - mcp__t3-code__pull_request_create: PR 作成時に push される現在ブランチを検査する
#   - feature/ fix/ docs/ test/ で始まるブランチ名だけを許可
#   - main / master / develop、スラッシュを含まない名前、その他のプレフィックスは禁止
#   - シェルのリダイレクト (2>&1, >/dev/null など) は git の引数として扱わない
# 違反時は stderr に理由を書いて exit 2 (Claude に理由が渡る)。

input=$(cat)
tool_name=$(jq -r '.tool_name // empty' <<<"$input")
command=$(jq -r '.tool_input.command // empty' <<<"$input")
cwd=$(jq -r '.cwd // empty' <<<"$input")
cwd=${cwd:-${CLAUDE_PROJECT_DIR:-$PWD}}

deny() {
  echo "$1" >&2
  exit 2
}

rename_hint() {
  cat <<EOF
ブランチ名 '$1' のまま push してはいけません。
git branch -m <新しい名前> で rename してから push してください。
ブランチ名は次のいずれかのプレフィックスで始める必要があります。
- feature/ (例: feature/add-foo)
- fix/     (例: fix/push-guard)
- docs/    (例: docs/update-readme)
- test/    (例: test/add-hook-test)
EOF
}

deny_branch() {
  local branch=$1
  case $branch in
  main | master | develop)
    deny "'$branch' ブランチへの push は禁止です。feature/ fix/ docs/ test/ のいずれかで始まる作業ブランチに rename してから push してください。"
    ;;
  *)
    deny "$(rename_hint "$branch")"
    ;;
  esac
}

# トークンがシェルのリダイレクトなら、読み飛ばすトークン数を返す。
# リダイレクトでなければ 0。`2>&1` や `>/dev/null` のようにターゲットが
# 同じトークンに付く場合は 1、`>` や `2>` のように次のトークンに付く場合は 2。
redirect_token_count() {
  if [[ $1 =~ ^[0-9]*(>>?|<<<?|<>|>\|)$ || $1 == '&>' || $1 == '&>>' ]]; then
    echo 2
  elif [[ $1 =~ ^[0-9]*(>>?|<<<?|<>|>\|) || $1 == '&>'* ]]; then
    echo 1
  else
    echo 0
  fi
}

check_push() {
  # $@: "git" の次のトークン以降
  local dir=$cwd
  local args=("$@")
  local i=0 n=${#args[@]} skip

  # git のグローバルオプションを読み飛ばして サブコマンドを探す
  while ((i < n)); do
    skip=$(redirect_token_count "${args[i]}")
    if ((skip > 0)); then
      i=$((i + skip))
      continue
    fi
    case ${args[i]} in
    -C)
      dir=${args[i + 1]:-$dir}
      i=$((i + 2))
      ;;
    -c | --git-dir | --work-tree | --namespace)
      i=$((i + 2))
      ;;
    -*) i=$((i + 1)) ;;
    *) break ;;
    esac
  done
  [[ ${args[i]:-} == push ]] || return 0
  i=$((i + 1))

  local positional=()
  while ((i < n)); do
    skip=$(redirect_token_count "${args[i]}")
    if ((skip > 0)); then
      i=$((i + skip))
      continue
    fi
    case ${args[i]} in
    --all | --mirror)
      deny "git push ${args[i]} は禁止です。ブランチ名を指定して push してください。"
      ;;
    -o | --push-option | --repo | --receive-pack | --exec) i=$((i + 2)) ;;
    -*) i=$((i + 1)) ;;
    *)
      positional+=("${args[i]}")
      i=$((i + 1))
      ;;
    esac
  done

  local current
  current=$(git -C "${dir:-.}" symbolic-ref --short -q HEAD 2>/dev/null || true)

  # positional[0] が remote、以降が refspec。refspec が無ければ現在のブランチ
  local refspecs=("${positional[@]:1}")
  if ((${#refspecs[@]} == 0)); then
    refspecs=("$current")
  fi

  local spec src dst
  for spec in "${refspecs[@]}"; do
    [[ -z $spec || $spec == tag ]] && continue
    spec=${spec#+}
    if [[ $spec == *:* ]]; then
      src=${spec%%:*}
      dst=${spec#*:}
    else
      src=$spec
      dst=$spec
    fi
    dst=${dst#refs/heads/}
    [[ $dst == HEAD ]] && dst=$current
    [[ -z $dst || $dst == refs/* ]] && continue

    case $dst in
    feature/* | fix/* | docs/* | test/*)
      ;;
    main | master | develop)
      deny_branch "$dst"
      ;;
    *)
      # 削除 (:branch) はブランチ名の規則の対象外
      [[ -z $src ]] && continue
      deny_branch "$dst"
      ;;
    esac
  done
}

# T3 Code の MCP ツール pull_request_create は Bash を経由せずにスレッドの
# ブランチを push するため、その呼び出しでも現在のブランチ名を検査する。
check_pull_request() {
  local branch
  branch=$(git -C "${cwd:-.}" symbolic-ref --short -q HEAD 2>/dev/null || true)
  if [[ -z $branch ]]; then
    deny "PR を作成するブランチを特定できませんでした。feature/ fix/ docs/ test/ のいずれかで始まる作業ブランチを checkout してから pull_request_create を呼んでください。"
  fi
  case $branch in
  feature/* | fix/* | docs/* | test/*)
    ;;
  *)
    deny_branch "$branch"
    ;;
  esac
}

if [[ $tool_name == mcp__*__pull_request_create ]]; then
  check_pull_request
  exit 0
fi

[[ -z $command ]] && exit 0

# ; && || | 改行 でコマンドを分割して、それぞれ検査する
while IFS= read -r segment; do
  read -ra tokens <<<"$segment"
  for idx in "${!tokens[@]}"; do
    if [[ ${tokens[idx]} == git || ${tokens[idx]} == */git ]]; then
      check_push "${tokens[@]:idx+1}"
      break
    fi
  done
done < <(sed -E 's/(&&|\|\||[;|])/\n/g' <<<"$command")

exit 0
