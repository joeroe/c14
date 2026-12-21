This is a patch release addressing a check error. It removes the dependency of 
several tests on an external connection.

## R CMD check results

0 errors | 0 warnings | 1 note

  Found the following (possibly) invalid URLs:
    URL: https://intcal.org/curves.html
      From: man/c14_curves.Rd
      Status: Error
      Message: libcurl error code 28:
        	Connection timed out after 60001 milliseconds

The website is temporarily unavailable (it is hosted on the same server whose
downtime caused the check error mentioned above.)
