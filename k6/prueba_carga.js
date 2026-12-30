// Prueba de carga (U2) contra la URL pública del portal.
// Ejecutar (contenedor efímero):
//   docker run --rm -i -e BASE_URL=https://<fqdn> grafana/k6:0.55.0 run - < k6/prueba_carga.js
import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.BASE_URL;

export const options = {
  stages: [
    { duration: '30s', target: 10 },
    { duration: '1m', target: 40 },
    { duration: '30s', target: 0 },
  ],
  thresholds: {
    http_req_failed: ['rate<0.01'],
    http_req_duration: ['p(95)<800'],
  },
  // Con certificado de staging de Let's Encrypt (dev) activar: insecureSkipTLSVerify: true,
};

export default function () {
  const salud = http.get(`${BASE_URL}/healthz`);
  check(salud, { 'healthz 200': (r) => r.status === 200 });

  const lote = http.get(`${BASE_URL}/publico/lotes/DEMO-001`);
  check(lote, {
    'lote 200': (r) => r.status === 200,
    'trae eventos': (r) => r.json('eventos').length >= 1,
  });
  sleep(1);
}
