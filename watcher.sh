#!/bin/sh

TARGET="${TARGET_CONTAINER:-nginx-proxy-manager}"
LABEL="${LABEL_KEY:-npm.connect}"

echo "=========================================="
echo " Label Watcher Service Started"
echo " Version			: 1.0.0"
echo " Target Container : $TARGET"
echo " Label Key        : $LABEL"
echo "=========================================="

# --- STEP 1: INITIAL STARTUP SCAN ---
echo "[*] Scanning existing running containers..."
RUNNING_CONTAINERS=$(docker ps -q)

if [ -n "$RUNNING_CONTAINERS" ]; then
  for id in $RUNNING_CONTAINERS; do
    HAS_LABEL=$(docker inspect --format "{{index .Config.Labels \"$LABEL\"}}" "$id" 2>/dev/null || true)

    if [ "$HAS_LABEL" = "true" ]; then
      NAME=$(docker inspect --format '{{.Name}}' "$id" 2>/dev/null | tr -d '/' || true)
      echo "[Initial Scan] Found labeled container: ${NAME:-$id}"

      NETS=$(docker inspect --format '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$id" 2>/dev/null || true)

      for net in $NETS; do
        if [ "$net" != "bridge" ] && [ "$net" != "host" ] && [ "$net" != "none" ]; then
          echo "    -> Connecting '$TARGET' to network: $net"
          docker network connect "$net" "$TARGET" 2>/dev/null || true
        fi
      done
    fi
  done
fi
echo "[*] Initial scan completed."
echo "=========================================="

# --- STEP 2: RECONNECTING EVENT LOOP ---
while true; do
  echo "[*] Connecting to Docker event stream..."

  # Format string includes action, container ID, and container name attribute
  docker events --filter 'type=container' --filter 'event=start' --filter 'event=destroy' --format '{{.Action}} {{.Actor.ID}} {{index .Actor.Attributes "name"}}' | while read -r event id name; do
    [ -z "$event" ] && continue

    C_NAME="${name:-$id}"

    # --- EVENT 1: CONTAINER STARTED ---
    if [ "$event" = "start" ]; then
      echo "[Event: START] Container started: $C_NAME ($id)"

      HAS_LABEL=$(docker inspect --format "{{index .Config.Labels \"$LABEL\"}}" "$id" 2>/dev/null || true)

      if [ "$HAS_LABEL" = "true" ]; then
        echo "  -> Container has '$LABEL=true'. Checking networks..."

        NETS=$(docker inspect --format '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "$id" 2>/dev/null || true)

        for net in $NETS; do
          if [ "$net" != "bridge" ] && [ "$net" != "host" ] && [ "$net" != "none" ]; then
            echo "    -> Connecting '$TARGET' to network: $net"
            docker network connect "$net" "$TARGET" 2>/dev/null || true
          fi
        done
      fi

    # --- EVENT 2: CONTAINER DESTROYED ---
    elif [ "$event" = "destroy" ]; then
      echo "[Event: DESTROY] Container removed: $C_NAME ($id)"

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
            echo "[-] Disconnecting '$TARGET' from empty network: $net"
            docker network disconnect "$net" "$TARGET" 2>/dev/null || true
          fi
        fi
      done
    fi
  done

  echo "[!] Docker event stream disconnected. Reconnecting in 3 seconds..."
  sleep 3
done
