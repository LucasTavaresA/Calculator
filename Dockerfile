FROM debian:bookworm-slim

ARG DOTNET_VERSION=10.0.403

RUN apt-get update && apt-get install -y --no-install-recommends \
# raylib dependencies
	build-essential libx11-dev libxcursor-dev libxrandr-dev \
	libxinerama-dev libxi-dev libgl-dev \
# dotnet dependencies
	wget ca-certificates libicu-dev \
# this makes the image smaller
	&& rm -rf /var/lib/apt/lists/*

WORKDIR /Calculator

RUN wget -q https://builds.dotnet.microsoft.com/dotnet/Sdk/$DOTNET_VERSION/dotnet-sdk-$DOTNET_VERSION-linux-x64.tar.gz \
	&& mkdir -p /root/dotnet \
	&& tar zxf dotnet-sdk-$DOTNET_VERSION-linux-x64.tar.gz -C /root/dotnet \
	&& rm dotnet-sdk-$DOTNET_VERSION-linux-x64.tar.gz
ENV DOTNET_ROOT=/root/dotnet
ENV PATH=$PATH:/root/dotnet/

COPY . .

RUN dotnet workload restore

RUN make raylib-linux release-linux

CMD ["sh"]
