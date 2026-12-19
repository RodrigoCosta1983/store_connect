# GoldenSky Android PROD 57

Base PROD56, integração homologada HML75. GoldenSky disponível sob as regras existentes de etiquetas.
AAB 1.0.13 (57), SHA-256 B882AF4E97207F22C5C829952FC515D1D0970AE2F5E797EF96857F14F79EAC4E.
Build Flutter 3.32.6:

flutter build appbundle --release --flavor prod -t lib/main_prod.dart --no-pub --dart-define=F10_ANDROID_ONLINE_CANDIDATE=true --dart-define=F12_A_ANDROID_FARMA_CANDIDATE=true --dart-define=GOLDENSKY_PROD=true --build-name=1.0.13 --build-number=57

Inventários registram bytes locais antes e depois. Finalizações de linha podem variar no checkout Git. Reproduzir os bytes do manifesto antes de comparar hashes. Configuração de assinatura privada local necessária.
Testes Flutter direcionados 6 PASS, Kotlin finalização 1/2/3 PASS. AAB assinado e validado. Homologação física PROD pendente.