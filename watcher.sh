#!/bin/sh

set -e

TARGET="${TARGET_CONTAINER:-nginx-proxy-manager}"
LABEL="${LABEL_KEY:-npm.connect}"

echo "=========================================="
echo " Label Watcher Service Started"
echo " Target Container : $TARGET"
echo " Label Key        : $LABEL"
echo "=========================================="

# Updated format string to use {{.Action}} and {{.Actor.ID}}
docker events --filter 'type=container' --filter 'event=start' --filter 'event=destroy' --format '{{.Action}} {{.Actor.ID}}' | while read -r event id; do

  # --- EVENT 1: CONTAINER STARTED ---
  if [ "$event" = "start" ]; then
    HAS_LABEL=$(docker inspect --format "{{index .Config.Labels \"$LABEL\"}}" "$id" 2>/dev/null || true)

    if [ "$HAS_LABEL" = "true" ]; then
      NAME=$(docker inspect --format '{{.Name}}' "$id" 2>/dev/null | tr -d '/')
      echo "[+] Container started with label: $NAME ($id)"

      NETS=$(docker inspect --format '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$id" 2>/dev/null || true)

      for net in $NETS; do
        if [ "$net" != "bridge" ] && [ "$net" != "host" ] && [ "$net" != "none" ]; then
          echo "    -> Connecting '$TARGET' to network: $net"
          docker network connect "$net" "$TARGET" 2>/dev/null || true
        fi
      done
    fi

  # --- EVENT 2: CONTAINER REMOVED (DESTROYED) ---
  elif [ "$event" = "destroy" ]; then
    # Scan all networks currently attached to TARGET_CONTAINER
    TARGET_NETS=$(docker inspect --format '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$TARGET" 2>/dev/null || true)

    for net in $TARGET_NETS; do
      if [ "$net" != "bridge" ] && [ "$net" != "host" ] && [ "$net" != "none" ]; then

        # Count containers remaining in this network
        MEMBERS=$(docker network inspect --format '{{range $k, $v := .Containers}}{{$k}} {{end}}' "$net" 2>/dev/null || true)

        COUNT=0
        for member in $MEMBERS; do
          COUNT=$((COUNT + 1))
        done

        # If TARGET_CONTAINER is the only remaining endpoint (COUNT <= 1), disconnect it
        if [ "$COUNT" -le 1 ]; then
          echo "[-] Container removed. Disconnecting '$TARGET' from empty network: $net"
          docker network disconnect "$net" "$TARGET" 2>/dev/null || true
        fi
      fi
    done
  fi

done