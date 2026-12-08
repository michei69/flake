FROM docker.io/oven/bun:latest
WORKDIR /app
COPY . .
RUN rm -rf .git
RUN bun install
RUN bun run build
ENV NODE_ENV=production
EXPOSE 12322
CMD ["bun", "run", "serve"]
