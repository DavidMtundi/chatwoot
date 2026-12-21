# Lean single-stage development image for Chatwoot CE (MIT)
# Uses locally cached ruby:3.4.13-alpine3.23 + Alpine 3.23 native Node 24.x
# Split into small cached layers for resilience on slower connections.
FROM ruby:3.4.13-alpine3.23

ARG PNPM_VERSION="10.2.0"
ENV PNPM_VERSION=${PNPM_VERSION}
ENV BUNDLER_VERSION=2.5.16
ENV BUNDLE_PATH="/gems"
ENV RAILS_ENV="development"
ENV NODE_ENV="development"
ENV EXECJS_RUNTIME="Node"
ENV RAILS_SERVE_STATIC_FILES="false"
ENV NODE_OPTIONS="--max-old-space-size=4096"
ENV PNPM_HOME="/root/.local/share/pnpm"
ENV PATH="$PNPM_HOME:$PATH"

# Layer 1: Lightweight runtime & Postgres dev libs
RUN apk add --no-cache \
  tzdata \
  openssl \
  openssl-dev \
  postgresql-client \
  postgresql-dev \
  yaml-dev \
  git \
  curl \
  xz \
  tar

# Layer 2: C/C++ toolchain for native Ruby gems (single stage, cached once)
RUN apk add --no-cache build-base linux-headers

# Layer 3: Node 24 + npm from Alpine 3.23
RUN apk add --no-cache nodejs npm

# Layer 4: Bundler + pnpm
RUN gem install bundler -v "$BUNDLER_VERSION" \
  && npm install -g pnpm@${PNPM_VERSION}

WORKDIR /app

# Layer 5: Ruby gems (cached by Gemfile.lock)
COPY Gemfile Gemfile.lock ./
RUN bundle config set --local force_ruby_platform true \
  && bundle install -j 4 -r 5

# Layer 6: Node packages (cached by pnpm-lock.yaml)
COPY package.json pnpm-lock.yaml ./
RUN pnpm install --fetch-retries 5 --fetch-retry-mintimeout 10000

RUN mkdir -p /app/log
COPY docker/entrypoints /app/docker/entrypoints

EXPOSE 3000
