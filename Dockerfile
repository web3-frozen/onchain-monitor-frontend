FROM node:26.14.0-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json* ./
RUN npm ci --ignore-scripts

FROM node:26.14.0-alpine AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM node:26.14.0-alpine AS runner
WORKDIR /app
ENV NODE_ENV=production
RUN addgroup --system --gid 1001 nodejs && adduser --system --uid 1001 nextjs
# Patch base-image OS packages: CVE-2026-124709 (HIGH) in libssl3 3.5.9-r0,
# fixed upstream in openssl 3.5.10-r0 (alpine v3.24 main).
RUN apk upgrade --no-cache libssl3 libcrypto3
# Remove npm and its bundled packages (tar, glob, minimatch, diff) to eliminate
# Trivy-detected vulnerabilities — standalone Next.js only needs the node runtime.
RUN npm cache clean --force && rm -rf /usr/local/lib/node_modules /usr/local/bin/npm /usr/local/bin/npx
COPY --from=builder /app/public ./public
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
USER nextjs
EXPOSE 3000
ENV PORT=3000
CMD ["node", "server.js"]
