# glibc Node toolchain, nonroot user, digest-pinned to match Workbench's
# Chainguard base-image posture. Next SSR needs Node in the final image, so this
# uses the Node runtime instead of Workbench's static nginx runtime.
FROM cgr.dev/chainguard/node:latest-dev@sha256:d8d07c3a2f262b5fd411f326c4e00addc63a0a347ad2fcb51cac85ba975600de AS deps
ENV NEXT_TELEMETRY_DISABLED=1
WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci

FROM cgr.dev/chainguard/node:latest-dev@sha256:d8d07c3a2f262b5fd411f326c4e00addc63a0a347ad2fcb51cac85ba975600de AS builder
ENV NEXT_TELEMETRY_DISABLED=1
WORKDIR /app

COPY --chown=node:node --from=deps /app/node_modules ./node_modules
COPY --chown=node:node . .
RUN npm run build

FROM cgr.dev/chainguard/node@sha256:a449e368255849f02b2c526bfdcbd3c144696e580f3ca2cdc77d43766f9d7db2 AS runner
ENV HOSTNAME=0.0.0.0
ENV NODE_ENV=production
ENV NEXT_TELEMETRY_DISABLED=1
ENV PORT=3000
WORKDIR /app

COPY --chown=node:node --from=builder /app/.next/standalone ./
COPY --chown=node:node --from=builder /app/.next/static ./.next/static
COPY --chown=node:node --from=builder /app/public ./public

# Run as the nonroot 'node' user (numeric UID) so the image satisfies the
# cluster's restricted PodSecurity. runAsNonRoot REQUIRES a numeric user — a
# name ("node") makes k8s reject the pod: "image has non-numeric user (node)".
# 65532 is the chainguard/node nonroot uid (== the 'node' user).
USER 65532

EXPOSE 3000

ENTRYPOINT ["node"]
CMD ["server.js"]
