FROM nginx:1.27-alpine

RUN rm -rf /usr/share/nginx/html/*

COPY website/index.html /usr/share/nginx/html/index.html
COPY website/natalia-kopacz.html /usr/share/nginx/html/natalia-kopacz.html
COPY website/assets/ /usr/share/nginx/html/assets/

# Make files readable by nginx regardless of the local file mode (e.g. 0600 on a developer machine).
RUN chmod -R a+rX /usr/share/nginx/html

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY nginx/security-headers.conf /etc/nginx/snippets/security-headers.conf

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1/ || exit 1

CMD ["nginx", "-g", "daemon off;"]
