# syntax=docker/dockerfile:1
FROM mcr.microsoft.com/dotnet/sdk:11.0 AS build
WORKDIR /src
COPY global.json Marmah90.sln ./
COPY Marmah90.Data/*.csproj Marmah90.Data/
COPY Marmah90.Repository/*.csproj Marmah90.Repository/
COPY Marmah90.Services/*.csproj Marmah90.Services/
COPY Marmah90.WebAPI/*.csproj Marmah90.WebAPI/
COPY Marmah90.WebAPI.Tests/*.csproj Marmah90.WebAPI.Tests/
RUN dotnet restore Marmah90.WebAPI/Marmah90.WebAPI.csproj
COPY . .
RUN dotnet publish Marmah90.WebAPI/Marmah90.WebAPI.csproj -c Release -o /app --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:11.0 AS final
WORKDIR /app
COPY --from=build /app .
# The club logos live on a mounted volume at /app/media. The directory is created here, owned by
# the user the API runs as, so a fresh named volume inherits that ownership and the app can write
# to it: without this the API died at startup with "Access to the path '/app/media' is denied".
RUN mkdir -p /app/media/clubs && chown -R $APP_UID /app/media
ENV ASPNETCORE_ENVIRONMENT=Production \
    ASPNETCORE_URLS=http://+:8080 \
    DOTNET_gcServer=0
EXPOSE 8080
USER $APP_UID
ENTRYPOINT ["dotnet", "Marmah90.WebAPI.dll"]
