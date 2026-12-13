# El sitio en dos etapas: node lo construye y lo verifica, y la imagen final es
# un nginx con dist/ y el conf generado, nada más.
#
# Si el verificador falla (una sección perdida, un style="" que rompería la
# CSP, un asset que no se copió), el build de la imagen falla y no se publica.

FROM node:22-alpine AS build
WORKDIR /src

# Cero dependencias: no hay npm install. Las fuentes ya están en assets/fonts,
# así que el build no sale a la red.
COPY . .
RUN node build.mjs && node scripts/check.mjs

# nginx-unprivileged y no el oficial, como museo: corre sin root y escucha en
# 8080, así que el contenedor no necesita root ni capabilities. El compose lo
# monta read-only encima de eso.
#
# La rama estable. Un tag de nginx congela el Alpine con el que se armó: el
# 1.29-alpine quedó en mayo de 2026, con curl, OpenSSL, zlib y musl de
# entonces. Por eso apk upgrade trae los arreglos de Alpine que salieron
# después; nginx no se mueve, porque la imagen lo fija en /etc/apk/world. curl
# sale: nginx no lo usa, y el healthcheck de infra es el wget de busybox. apk
# necesita root, y después se vuelve al usuario 101 de la imagen. Va antes de
# los COPY, para que ningún paquete pise lo que se copia.
# La imagen sale de nginx/: la de nginxinc/ dejó de publicarse en nginx 1.30.6
# (octubre de 2026), y 1.30.7 a 1.30.9 trajeron arreglos de seguridad.
FROM nginx/nginx-unprivileged:1.30-alpine

USER root
RUN apk upgrade --no-cache && apk del curl
USER 101

COPY --from=build --chown=root:root /src/dist /usr/share/nginx/html
COPY --from=build --chown=root:root /src/deploy/nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 8080
