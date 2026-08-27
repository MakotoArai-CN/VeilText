#include "veiltext_client.h"

#include <curl/curl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

struct mem {
    char *data;
    size_t len;
};

static size_t write_cb(char *ptr, size_t size, size_t nmemb, void *userdata) {
    size_t total = size * nmemb;
    struct mem *m = (struct mem *)userdata;
    char *n = (char *)realloc(m->data, m->len + total + 1);
    if (!n) return 0;
    m->data = n;
    memcpy(m->data + m->len, ptr, total);
    m->len += total;
    m->data[m->len] = '\0';
    return total;
}

int veiltext_http_post(const char *base_url, const char *path,
                       const char *json_body, char **out_body) {
    if (!base_url || !path || !json_body || !out_body) return -1;
    *out_body = NULL;

    size_t url_len = strlen(base_url) + strlen(path) + 1;
    char *url = (char *)malloc(url_len);
    if (!url) return -1;
    snprintf(url, url_len, "%s%s", base_url, path);

    CURL *curl = curl_easy_init();
    if (!curl) {
        free(url);
        return -1;
    }

    struct mem m = {0};
    struct curl_slist *headers = NULL;
    headers = curl_slist_append(headers, "Content-Type: application/json");

    curl_easy_setopt(curl, CURLOPT_URL, url);
    curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers);
    curl_easy_setopt(curl, CURLOPT_POSTFIELDS, json_body);
    curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, write_cb);
    curl_easy_setopt(curl, CURLOPT_WRITEDATA, &m);

    CURLcode rc = curl_easy_perform(curl);
    long status = -1;
    if (rc == CURLE_OK) {
        curl_easy_getinfo(curl, CURLINFO_RESPONSE_CODE, &status);
        *out_body = m.data;
        m.data = NULL;
    } else {
        free(m.data);
        status = -1;
    }

    curl_slist_free_all(headers);
    curl_easy_cleanup(curl);
    free(url);
    return (int)status;
}
