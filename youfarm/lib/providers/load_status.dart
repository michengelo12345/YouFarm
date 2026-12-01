/// Estado de uma operação assíncrona, igual para todos os providers.
///
/// - [idle]: ainda não começou.
/// - [loading]: em andamento.
/// - [success]: terminou bem.
/// - [error]: falhou (a mensagem fica em `errorMessage` do provider).
enum LoadStatus { idle, loading, success, error }
