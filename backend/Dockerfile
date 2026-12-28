FROM node:20-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm install --omit=dev

FROM node:20-alpine
WORKDIR /app

# 1. Patch Alpine OS CVEs & strip unused package managers (npm/corepack/yarn)
RUN apk upgrade --no-cache \
  && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
            /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack \
            /opt/yarn* /usr/local/bin/yarn /usr/local/bin/yarnpkg \
  && addgroup -g 1001 -S appgroup && adduser -u 1001 -S appuser -G appgroup

COPY --from=builder /app/node_modules ./node_modules
COPY server.js ./

RUN chown -R 1001:1001 /app
USER 1001:1001

EXPOSE 5000
CMD ["node", "server.js"]
