# ---- build stage ----
FROM eclipse-temurin:21-jdk AS build
WORKDIR /app

# Resolve dependencies first so Docker can cache this layer between builds.
COPY gradle gradle
COPY gradlew build.gradle settings.gradle ./
RUN chmod +x gradlew
RUN ./gradlew dependencies --no-daemon

# Compile and package the Spring Boot jar (tests run in CI / locally).
COPY src src
RUN ./gradlew clean bootJar --no-daemon -x test

# ---- runtime stage ----
FROM eclipse-temurin:21-jre
WORKDIR /app

# Run as a non-root user.
RUN useradd --system --create-home appuser
COPY --from=build /app/build/libs/*.jar app.jar
USER appuser

EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
