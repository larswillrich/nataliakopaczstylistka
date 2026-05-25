FROM nginx:1.27-alpine

RUN rm -rf /usr/share/nginx/html/*

COPY website/index.html /usr/share/nginx/html/index.html
COPY ["website/Natalia Kopacz — Personal Men's Stylist · Warszawa.html", "/usr/share/nginx/html/natalia-kopacz.html"]

COPY ["website/Natalia Kopacz — Personal Men's Stylist · Warszawa_files/", "/usr/share/nginx/html/assets/"]

RUN cp /usr/share/nginx/html/assets/i18n.js /usr/share/nginx/html/i18n.js

COPY nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1

CMD ["nginx", "-g", "daemon off;"]
