FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /src
COPY pom.xml ./
COPY projects/ projects/
ARG SERVICE
RUN mvn -B -ntp -pl "projects/${SERVICE}" -am -DskipTests package \
    && cp "projects/${SERVICE}/target/${SERVICE}-0.0.1.jar" /app.jar

FROM eclipse-temurin:21-jre-jammy
WORKDIR /app
COPY --from=build /app.jar /app/app.jar
USER 10001:10001
ENTRYPOINT ["java", "-jar", "/app/app.jar"]
