# Base Ruby + Node 24 + libvips build using Alpine 3.23 native packages
FROM ruby:3.4.13-alpine3.23 AS pre-builder

ARG PNPM_VERSION="10.2.0"
ENV PNPM_VERSION=${PNPM_VERSION}

# ARG default to production settings
# For development docker-compose file overrides ARGS
ARG BUNDLE_WITHOUT="development:test"
ENV BUNDLE_WITHOUT=${BUNDLE_WITHOUT}
ENV BUNDLER_VERSION=2.5.16

ARG RAILS_SERVE_STATIC_FILES=true
ENV RAILS_SERVE_STATIC_FILES=${RAILS_SERVE_STATIC_FILES}

ARG RAILS_ENV=production
ENV RAILS_ENV=${RAILS_ENV}

ARG NODE_OPTIONS="--max-old-space-size=4096"
ENV NODE_OPTIONS=${NODE_OPTIONS}

ENV BUNDLE_PATH="/gems"

RUN apk update && apk add --no-cache \
  openssl \
  openssl-dev \
  tar \
  build-base \
  tzdata \
  postgresql-dev \
  postgresql-client \
  git \
  curl \
  xz \
  musl \
  musl-dev \
  ruby-full \
  ruby-dev \
  gcc \
  make \
  g++ \
  linux-headers \
  nodejs \
  npm \
  vips \
  vips-dev \
  && mkdir -p /var/app \
  && gem install bundler -v "$BUNDLER_VERSION"

RUN npm install -g pnpm@${PNPM_VERSION}

ENV PNPM_HOME="/root/.local/share/pnpm"
ENV PATH="$PNPM_HOME:$PATH"

WORKDIR /app

COPY Gemfile Gemfile.lock ./

RUN bundle config set --local force_ruby_platform true

# grpc compiles with one C++ job per CPU by default, which exhausts memory on small servers
ENV GRPC_RUBY_BUILD_PROCS="4"

# BUNDLE_WITHOUT keeps development and test gems out of production images.
# Downloads persist in a cache mount, so an interrupted build resumes. Truncated
# gems are removed between attempts because Bundler does not download them again.
RUN --mount=type=cache,target=/gems/ruby/3.4.0/cache \
  for attempt in 1 2 3 4 5; do \
    for gem in /gems/ruby/3.4.0/cache/*.gem; do \
      tar -tf "$gem" > /dev/null 2>&1 || rm -f "$gem"; \
    done; \
    bundle install -j 4 -r 5 && break; \
  done \
  && bundle check

COPY package.json pnpm-lock.yaml ./
RUN --mount=type=cache,target=/root/.local/share/pnpm/store \
  pnpm install --fetch-retries 5 --fetch-retry-mintimeout 10000

COPY . /app

RUN mkdir -p /app/log

# Generate production assets if production environment
RUN if [ "$RAILS_ENV" = "production" ]; then \
  SECRET_KEY_BASE_DUMMY=1 RAILS_LOG_TO_STDOUT=enabled bundle exec rake assets:precompile \
  && rm -rf spec tests node_modules tmp/cache tmp/local_secret.txt; \
  fi

# Rails serves the .gz copy of a static file to browsers that accept it
RUN if [ "$RAILS_ENV" = "production" ]; then \
  find public/vite -type f \( -name "*.js" -o -name "*.css" -o -name "*.svg" \) -size +1k \
    -exec gzip -9 -k {} +; \
  fi

# Generate .git_sha file with current commit hash
RUN git rev-parse HEAD > /app/.git_sha

# Remove unnecessary files
RUN rm -rf /gems/ruby/3.4.0/cache/*.gem \
  && find /gems/ruby/3.4.0/gems/ \( -name "*.c" -o -name "*.o" \) -delete \
  && rm -rf .git \
  && rm -f .gitignore

# Final stage
FROM ruby:3.4.13-alpine3.23

ARG PNPM_VERSION="10.2.0"
ENV PNPM_VERSION=${PNPM_VERSION}

ARG BUNDLE_WITHOUT="development:test"
ENV BUNDLE_WITHOUT=${BUNDLE_WITHOUT}
ENV BUNDLER_VERSION=2.5.16

ARG EXECJS_RUNTIME="Disabled"
ENV EXECJS_RUNTIME=${EXECJS_RUNTIME}

ARG RAILS_SERVE_STATIC_FILES=true
ENV RAILS_SERVE_STATIC_FILES=${RAILS_SERVE_STATIC_FILES}

ARG BUNDLE_FORCE_RUBY_PLATFORM=1
ENV BUNDLE_FORCE_RUBY_PLATFORM=${BUNDLE_FORCE_RUBY_PLATFORM}

ARG RAILS_ENV=production
ENV RAILS_ENV=${RAILS_ENV}
ENV BUNDLE_PATH="/gems"

# Runtime libraries only; compilers and headers stay in the build stage.
# The cache mount keeps finished downloads when a slow mirror interrupts an attempt.
RUN --mount=type=cache,target=/etc/apk/cache \
  for attempt in 1 2 3 4 5; do \
    apk update && apk upgrade && apk add \
      openssl \
      tzdata \
      postgresql-client \
      imagemagick \
      git \
      vips \
      poppler-utils \
      nodejs \
      && installed=true && break; \
  done \
  && [ "$installed" = true ] \
  && gem install bundler -v "$BUNDLER_VERSION"

# Restrict libvips to its trusted image loaders when generating variants
ENV VIPS_BLOCK_UNTRUSTED=1

RUN if [ "$RAILS_ENV" != "production" ]; then \
  apk add --no-cache curl npm \
  && npm install -g pnpm@${PNPM_VERSION} \
  && pnpm --version; \
  fi

ENV PNPM_HOME="/root/.local/share/pnpm"
ENV PATH="$PNPM_HOME:$PATH"

COPY --from=pre-builder /gems/ /gems/
COPY --from=pre-builder /app /app
COPY --from=pre-builder /app/.git_sha /app/.git_sha

WORKDIR /app

EXPOSE 3000
