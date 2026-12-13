// keycloak-js loads this page in a hidden iframe to find an open session without leaving the site
parent.postMessage(location.href, location.origin);
