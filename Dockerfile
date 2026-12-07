# --- Étape 1 : Compilation ---
FROM node:24-alpine AS build
WORKDIR /app

COPY package*.json ./
RUN npm ci

COPY . .
RUN npm run build

# --- Étape 2 : Production ---
FROM node:24-alpine
WORKDIR /app

COPY package*.json ./
RUN npm ci --omit=dev

COPY --from=build /app/dist ./dist

ARG GIT_SHA
ARG BUILD_DATE
ENV GIT_SHA=${GIT_SHA}
ENV BUILD_DATE=${BUILD_DATE}
LABEL org.opencontainers.image.source="https://github.com/mathis0409/Automatisation-TP1"

USER node
EXPOSE 3000
CMD ["node", "dist/main.js"]