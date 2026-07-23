FROM alpine:latest

# Install official Docker CLI
RUN apk add --no-cache docker-cli

# Copy and make watcher script executable
COPY watcher.sh /watcher.sh
RUN chmod +x /watcher.sh

ENTRYPOINT ["/watcher.sh"]