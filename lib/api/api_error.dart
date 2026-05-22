String humanizeApiError(Object error) {
  final raw = error.toString();
  final lower = raw.toLowerCase();

  if (lower.contains('socketexception') ||
      lower.contains('connection refused') ||
      lower.contains('failed host lookup')) {
    return 'Серверге қосыла алмадық. Backend іске қосылғанын және API адресі дұрыс екенін тексеріңіз.';
  }

  if (lower.contains('timed out') || lower.contains('timeout')) {
    return 'Сервер ұзақ жауап беріп жатыр. Интернетті тексеріп, қайта байқап көріңіз.';
  }

  if (lower.contains('handshakeexception') || lower.contains('certificate')) {
    return 'Қауіпсіз қосылым қатесі (SSL). API адресін/сертификатты тексеріңіз.';
  }

  return 'Желі қатесі. Қайта байқап көріңіз.';
}
