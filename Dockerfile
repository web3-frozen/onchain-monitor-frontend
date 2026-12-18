FROM node:26.15.1-alpine AS deps
WORKDIR /app
COPY package.json package-lock.json* ./
RUN npm ci --ignore-scripts

FROM node:26.15.1-alpine AS builder
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM node:26.15.1-alpine AS runner
WORKDIR /app
ENV NODE_ENV=production
RUN addgroup --system --gid 1001 nodejs && adduser --system --uid 1001 nextjs
# Patch base-image OS packages flagged by Trivy: CVE-2026-124747 (HIGH) in
# busybox 1.38.0-r9, fixed upstream in busybox 1.38.0-r12+ (Alpine 3.25 main),
# plus earlier openssl fixes (CVE-2026-124709).
RUN apk upgrade --no-cache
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
