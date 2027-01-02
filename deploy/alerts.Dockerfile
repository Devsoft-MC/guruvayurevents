FROM mcr.microsoft.com/dotnet/aspnet:10.0-noble
WORKDIR /app
COPY publish/ ./
RUN chmod -R a+rX /app
USER $APP_UID
ENTRYPOINT ["dotnet","EnquiryAlerts.dll"]
