# Production-mode image built from this checkout. It starts from the development
# image, which already holds the compiled gems and node packages.
FROM chatwoot:development

ENV RAILS_ENV="production"
ENV EXECJS_RUNTIME="Disabled"
ENV RAILS_SERVE_STATIC_FILES="true"
ENV VIPS_BLOCK_UNTRUSTED="1"

COPY . /app

# NODE_ENV stays unset while building: "development" would produce a development
# bundle, and "production" would make pnpm drop the build tools.
RUN git rev-parse HEAD > /app/.git_sha \
  && env -u NODE_ENV CI=true SECRET_KEY_BASE_DUMMY=1 bundle exec rake assets:precompile \
  && test -f public/packs/js/sdk.js \
  && test -d public/vite \
  && rm -rf .git tmp/cache

ENV NODE_ENV="production"

EXPOSE 3000
CMD ["bundle", "exec", "rails", "s", "-p", "3000", "-b", "0.0.0.0"]
