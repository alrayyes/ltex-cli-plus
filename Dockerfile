# Debian, not Alpine: ltex-ls-plus ships its own JRE, and that JRE is
# glibc-linked - it dies on musl before it reads a word.
FROM debian:bookworm-slim@sha256:e67eeead736ff7bbe258ef088bff683635c561b1fcfefad0806c1df4ab49ce0e

ARG LTEX_VERSION=19.0.0

# The archive has a "./" entry. Left to itself, tar copies its owner and 700
# mode onto /opt, and no other user can reach ltex, hence the two flags below.
#
# git and nodejs stay installed (not purged below): every consuming repo's CI
# runs this image as a `container:` job, and actions/checkout needs both to
# check the repo out at all - each one was apt-get installing them itself on
# top of this image on every single run before this.
RUN apt-get update -qq \
    && apt-get install -y -qq --no-install-recommends ca-certificates curl git nodejs \
    && curl -sSLo /tmp/ltex.tar.gz "https://github.com/ltex-plus/ltex-ls-plus/releases/download/${LTEX_VERSION}/ltex-ls-plus-${LTEX_VERSION}-linux-x64.tar.gz" \
    && tar xzf /tmp/ltex.tar.gz -C /opt --no-same-owner --no-overwrite-dir \
    && ln -s "/opt/ltex-ls-plus-${LTEX_VERSION}/bin/ltex-cli-plus" /usr/local/bin/ltex-cli-plus \
    && rm /tmp/ltex.tar.gz \
    && apt-get purge -y -qq curl \
    && apt-get autoremove -y -qq \
    && rm -rf /var/lib/apt/lists/*

ENTRYPOINT ["/usr/local/bin/ltex-cli-plus"]
