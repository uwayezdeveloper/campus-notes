
FROM node:24-slim

WORKDIR /app

# Install production dependencies
COPY package.json package-lock.json ./
RUN npm ci --omit=dev

# Copy application files
COPY src/ ./src/
COPY public/ ./public/
COPY seed/ ./seed/

# Prepare persistent database directory
RUN mkdir -p /data \
    && chown -R node:node /app /data

ENV NODE_ENV=production
ENV PORT=3000
ENV DB_PATH=/data/campus-notes.db

# Run as non-root user
USER node

EXPOSE 3000

CMD ["node", "src/server.js"]

# Report healthy only when /health answers 200 (used by Compose service_healthy)
HEALTHCHECK --interval=10s --timeout=3s --start-period=10s --retries=3 \
  CMD node -e "require('http').get('http://localhost:3000/health',r=>process.exit(r.statusCode===200?0:1)).on('error',()=>process.exit(1))"
