#!/bin/bash
# Publish website content from Obsidian vault to Hugo content directory
#
# Usage:
#   bash publish.sh              Sync all vault content to Hugo
#   bash publish.sh writing      Sync writing/ only
#   bash publish.sh pebbles      Sync Pebbles/ to notes/ only ("notes" works too)
#   bash publish.sh pages        Sync standalone pages only
#   bash publish.sh deploy       Sync all, then commit and push
#   bash publish.sh --hierarchydeploy-only   Skip sync, just commit and push current state

VAULT="$HOME/Documents/Obsidian/Website"
HUGO_CONTENT="$HOME/work/gianna-brachetti.com/content"
HUGO_ROOT="$HOME/work/gianna-brachetti.com"

# Convert filename to slug: lowercase, spaces to hyphens, dots to hyphens, strip non-alphanumeric except hyphens
slugify() {
  echo "$1" | sed 's/\.md$//' | tr '[:upper:]' '[:lower:]' | tr ' .' '-' | sed 's/[^a-z0-9-]//g' | sed 's/--*/-/g' | sed 's/^-//;s/-$//'
}

sync_dir() {
  local src="$1"
  local dest="$2"
  local label="$3"
  local count=0

  [ -d "$src" ] || { echo "$label: source not found, skipping"; return; }
  mkdir -p "$dest"

  for f in "$src"/*.md; do
    [ -f "$f" ] || continue
    local name=$(basename "$f")
    [[ "$name" == .~lock.* ]] && continue
    [ "$name" = "_index.md" ] && { cp "$f" "$dest/_index.md"; continue; }
    local slug=$(slugify "$name")
    if [ -d "$dest/$slug" ]; then
      # Has its own folder with images: update the text in there
      cp "$f" "$dest/$slug/index.md"
    else
      cp "$f" "$dest/${slug}.md"
    fi
    count=$((count + 1))
  done
  echo "$label: synced $count file(s)"
}

sync_writing() {
  sync_dir "$VAULT/Writing" "$HUGO_CONTENT/writing" "writing"
}

# Called "Pebbles" in Obsidian and on the site; the folder and URLs stay /notes/
sync_notes() {
  sync_dir "$VAULT/Pebbles" "$HUGO_CONTENT/notes" "pebbles"
}

sync_pages() {
  local count=0

  # Root-level standalone pages
  for f in "$VAULT"/*.md; do
    [ -s "$f" ] || continue  # skips empty files
    local name=$(basename "$f")
    [ "$name" = "_index.md" ] && { cp "$f" "$HUGO_CONTENT/_index.md"; continue; }
    cp "$f" "$HUGO_CONTENT/$name"
    count=$((count + 1))
  done

  # Subdirectories (about, de, reads, resources, speaking)
  # Folder names in Obsidian may start with a capital letter
  for dir in about de reads resources speaking; do
    local src=$(find "$VAULT" -maxdepth 1 -type d -iname "$dir" | head -1)
    if [ -n "$src" ]; then
      mkdir -p "$HUGO_CONTENT/$dir"
      for f in "$src"/*.md; do
        [ -f "$f" ] || continue
        local name=$(basename "$f")
        cp "$f" "$HUGO_CONTENT/$dir/$name"
        count=$((count + 1))
      done
    fi
  done

  echo "pages: synced $count file(s)"
}

sync_all() {
  sync_writing
  sync_notes
  sync_pages
}

deploy() {
  cd "$HUGO_ROOT" || exit 1

  # Stage only non-draft content (repo is public; drafts must not be committed)
  local staged=0
  local skipped=0
  for f in $(find content/ -name '*.md' -newer .git/index -o -name '*.md' ! -path '*/.git/*' | sort -u); do
    [ -f "$f" ] || continue
    # Skip files without frontmatter or with draft: true (repo is public)
    if ! head -1 "$f" | grep -q '^---'; then
      skipped=$((skipped + 1))
      continue
    fi
    if head -10 "$f" | grep -q '^draft: *true'; then
      skipped=$((skipped + 1))
      continue
    fi
    git add "$f"
    staged=$((staged + 1))
  done

  # Also stage non-md content files (images, etc.) that changed
  for f in $(git status --porcelain content/ | grep -v '\.md$' | awk '{print $2}'); do
    [ -f "$f" ] || continue
    git add "$f"
    staged=$((staged + 1))
  done

  local changes=$(git diff --cached --name-only)
  if [ -z "$changes" ]; then
    [ "$skipped" -gt 0 ] && echo "Skipped $skipped draft(s). No publishable changes to deploy."
    [ "$skipped" -eq 0 ] && echo "No content changes to deploy."
    return 0
  fi

  echo ""
  echo "Changes to deploy ($staged file(s), $skipped draft(s) skipped):"
  git diff --cached --stat
  echo ""

  # Voice check: warning only, never blocks. See ~/.config/voice/README.md
  local voice_checker="$HOME/.config/voice/voice_check.py"
  if [ -f "$voice_checker" ]; then
    local voice_files=$(git diff --cached --name-only -- content/writing content/notes | grep '\.md$' | grep -v '_index\.md$')
    if [ -n "$voice_files" ]; then
      echo "Voice check (warnings only, does not block):"
      python3 "$voice_checker" $voice_files | grep -v '\[info\]'
      echo ""
    fi
  fi

  read -p "Commit and push these changes? [y/N] " confirm
  case "$confirm" in
    [yY]|[yY][eE][sS])
      git commit -m "Update website content"
      git push
      echo "Deployed."
      ;;
    *)
      git reset HEAD -- content/ > /dev/null
      echo "Skipped. Nothing was committed."
      ;;
  esac
}

case "${1:-all}" in
  writing)     sync_writing ;;
  pebbles|notes) sync_notes ;;
  pages)       sync_pages ;;
  all)         sync_all ;;
  deploy)      sync_all; deploy ;;
  deploy-only) deploy ;;
  *)           echo "Usage: bash publish.sh [writing|pebbles|pages|all|deploy|deploy-only]" ;;
esac

echo ""
echo "Done. Preview: cd $HUGO_ROOT && hugo server"
