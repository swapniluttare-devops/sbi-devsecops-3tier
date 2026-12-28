FROM nginxinc/nginx-unprivileged:1.27-alpine
# Patch Alpine OS CVEs as root, then immediately drop back to non-root UID 101
USER root
RUN apk upgrade --no-cache
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY index.html /usr/share/nginx/html/index.html
USER 101:101
EXPOSE 8080
