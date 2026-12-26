# ARK Alertas (iOS)

App iOS de alertas do ARKbancada. Sem Mac: a compilação roda na nuvem (GitHub Actions).

- Testar o core (Linux, via Docker):
  `docker run --rm -v "C:/G-Menu/estudo-apostas/ark-alertas-ios/ARKCore:/w" -w /w swift:6.1 swift test`
- Gerar build: workflow `build.yml` no GitHub Actions (aba Actions).
- Repositório público: nunca commitar tokens ou arquivos `.p8`.
