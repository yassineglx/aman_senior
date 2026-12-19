package ma.emsi.amansenior.shared;

import java.util.Optional;

public interface TokenAuthenticator {
    Optional<AuthenticatedPrincipal> authenticate(String bearerToken);
}
