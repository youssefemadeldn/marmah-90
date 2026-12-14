# The portal is a static bundle: build it with the portal's own toolchain, then let nginx serve it.
# The build context is the repository root, because the bundle needs nothing but portal/.
FROM node:22-alpine AS build
WORKDIR /app
COPY portal/package.json portal/package-lock.json ./
RUN npm ci
COPY portal/ ./
RUN npx ng build --configuration staging

FROM nginx:1.27-alpine
COPY portal/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/dist/portal/browser /usr/share/nginx/html
EXPOSE 80
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://localhost/ >/dev/null || exit 1
