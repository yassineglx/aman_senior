package ma.emsi.amansenior.identity.internal;

import ma.emsi.amansenior.shared.AuthenticatedPrincipal;
import ma.emsi.amansenior.shared.TokenAuthenticator;
import org.springframework.stereotype.Service;

import java.util.Optional;

@Service
class DatabaseTokenAuthenticator implements TokenAuthenticator {

    private final JwtTokenService jwtTokenService;
    private final UserRepository userRepository;

    DatabaseTokenAuthenticator(JwtTokenService jwtTokenService, UserRepository userRepository) {
        this.jwtTokenService = jwtTokenService;
        this.userRepository = userRepository;
    }

    @Override
    public Optional<AuthenticatedPrincipal> authenticate(String bearerToken) {
        return jwtTokenService.parseAndVerify(bearerToken)
                .filter(claims -> userRepository.findById(claims.userId())
                        .filter(u -> "ACTIVE".equals(u.getStatus()))
                        .filter(u -> u.getTokenVersion() == claims.tokenVersion())
                        .isPresent())
                .map(jwtTokenService::toPrincipal);
    }
}
