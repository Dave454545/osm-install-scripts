#######################################################################################
# Copyright ETSI Contributors and Others.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#    http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
# implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#######################################################################################

FROM ubuntu:22.04 AS install

ARG APT_PROXY
RUN if [ ! -z $APT_PROXY ] ; then \
    echo "Acquire::http::Proxy \"$APT_PROXY\";" > /etc/apt/apt.conf.d/proxy.conf ;\
    echo "Acquire::https::Proxy \"$APT_PROXY\";" >> /etc/apt/apt.conf.d/proxy.conf ;\
    fi

RUN DEBIAN_FRONTEND=noninteractive apt-get --yes update && \
    DEBIAN_FRONTEND=noninteractive apt-get --yes install \
    gcc=4:11.* \
    python3=3.10.* \
    python3-dev=3.10.* \
    python3-pip=22.0.* \
    curl=7.81.* \
    git=1:2.34.* \
    && rm -rf /var/lib/apt/lists/*

#######################################################################################
# End of common preparation

RUN pip3 install --upgrade pip
RUN pip3 install git+https://osm.etsi.org/gerrit/osm/common

# RUN pip3 install \
#     -r /usr/lib/python3/dist-packages/osm_common/requirements.txt
RUN pip3 install requests==2.32.3

#######################################################################################
FROM ubuntu:22.04 AS final

ARG APT_PROXY
RUN if [ ! -z $APT_PROXY ] ; then \
    echo "Acquire::http::Proxy \"$APT_PROXY\";" > /etc/apt/apt.conf.d/proxy.conf ;\
    echo "Acquire::https::Proxy \"$APT_PROXY\";" >> /etc/apt/apt.conf.d/proxy.conf ;\
    fi

RUN DEBIAN_FRONTEND=noninteractive apt-get --yes update && \
    DEBIAN_FRONTEND=noninteractive apt-get --yes install \
    python3-minimal=3.10.* \
    && rm -rf /var/lib/apt/lists/*

COPY --from=INSTALL /usr/lib/python3/dist-packages /usr/lib/python3/dist-packages
COPY --from=INSTALL /usr/local/lib/python3.10/dist-packages  /usr/local/lib/python3.10/dist-packages

#######################################################################################
# End of common preparation

RUN rm -f /etc/apt/apt.conf.d/proxy.conf

LABEL authors="Alexandre Sabbadin"

COPY --from=INSTALL /usr/bin/osm* /usr/bin/

RUN mkdir /placement

COPY /placement/* /placement/

WORKDIR /placement

ENV OSMSPM_MESSAGE_DRIVER=kafka
ENV OSMSPM_MESSAGE_HOST=kafka
ENV OSMSPM_MESSAGE_PORT=9092

ENV OSMSPM_DATABASE_DRIVER=mongo
ENV OSMSPM_DATABASE_URI=mongodb://mongodb-k8s:27017

CMD [ "python3", "server.py" ]
