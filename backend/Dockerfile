FROM node:20-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm install --omit=dev

FROM node:20-alpine
WORKDIR /app

RUN addgroup -g 1001 -S appgroup && adduser -u 1001 -S appuser -G appgroup

COPY --from=builder /app/node_modules ./node_modules
COPY server.js ./

RUN chown -R 1001:1001 /app
USER 1001:1001

EXPOSE 5000
CMD ["node", "server.js"]
