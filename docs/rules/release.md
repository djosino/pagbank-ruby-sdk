# Release

### Crie tag e release só pelo workflow manual

**Por quê**: tag à mão diverge de `REVISION` e do changelog e não é reproduzível; release disparado por merge publica no RubyGems sem ninguém ter pedido.

**Como aplicar**: com as notas em `## [Unreleased]` já na `main`, rode *Actions > Release > Run workflow* (ou a skill `/release`) escolhendo `patch`, `minor` ou `major`. O `release.yml` sobe `REVISION`, move as notas, commita `chore(release)` na `main`, cria `vX.Y.Z`, o GitHub Release com o `.gem` e publica no RubyGems. Não abra PR de release nem edite `REVISION` à mão. Se um job falhar depois do push, use *Re-run failed jobs* em vez de um disparo novo.

**Como verificar**: `spec/conventions/release_workflow_spec.rb` (só `workflow_dispatch`) e `spec/conventions/prepare_release_spec.rb`; o workflow falha antes do CI se `[Unreleased]` está vazio ou a tag existe.

### Mantenha a versão só em REVISION

**Por quê**: uma fonte única evita gemspec, constante e tag diferentes.

**Como aplicar**: `lib/pagbank_sdk/version.rb` lê `REVISION`. Antes da 1.0.0, mudança incompatível sobe a versão menor e entra como **BREAKING**.

**Como verificar**: `spec/pagbank_sdk_spec.rb` compara `PagBankSDK::VERSION` com `REVISION`.

### Registre mudanças visíveis em Unreleased

**Por quê**: as notas do release saem do changelog, e sem nota o workflow se recusa a lançar.

**Como aplicar**: uma linha em `## [Unreleased]` por PR com mudança visível ao consumidor.

**Como verificar**: `bin/changelog-notes` (coberto por `spec/conventions/changelog_notes_spec.rb`) falha sem a seção da versão.
