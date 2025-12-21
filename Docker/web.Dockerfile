FROM node:20-alpine AS build
WORKDIR /app
COPY web/package*.json ./web/
RUN cd /app/web && npm install
COPY web /app/web
WORKDIR /app/web
RUN npm run build

FROM node:20-alpine
WORKDIR /app/web
COPY --from=build /app/web/dist ./dist
COPY --from=build /app/web/package*.json ./
RUN npm install serve -g

EXPOSE 8080
CMD ["serve", "-s", "dist", "-l", "8080"]
