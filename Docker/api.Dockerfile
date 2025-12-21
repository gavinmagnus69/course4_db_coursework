FROM node:20-alpine

WORKDIR /app

COPY api/package*.json ./api/
RUN cd /app/api && npm install --production

COPY api /app/api

WORKDIR /app/api

EXPOSE 3000

CMD ["npm", "start"]
